/// Opens folders in a window. A folder belongs to one window at a time: one that is open elsewhere brings that window
/// to the front. What the window shows is told to the core, which saves it for the next start, and becomes the window's
/// title and the last session (`openForWindow` in `src/lib/App.svelte`, `replaceWorkspace` in `repo.svelte.ts`).
@MainActor
public final class WindowOpener {
    /// Brings the window with this label to the front.
    public var focus: (String) -> Void = { _ in }
    public var showTitle: (String) -> Void = { _ in }

    private let client: CoreClient
    private let windowLabel: String
    private let store: WorkspaceStore
    private let settings: SettingsStore
    /// Only the last folder asked for opens.
    private var requests = 0
    private var isClosed = false
    /// What is on its way to the core, one after the other, so that the last word stays the last one.
    private var telling: Task<Void, Never>?

    public init(client: CoreClient, windowLabel: String, store: WorkspaceStore, settings: SettingsStore) {
        self.client = client
        self.windowLabel = windowLabel
        self.store = store
        self.settings = settings
        store.didShowFolders = { [weak self] in
            self?.foldersChanged()
        }
    }

    /// What the window shows now.
    public var content: WindowContent {
        WindowContent(folderPaths: store.folders.map(\.root))
    }

    /// Opens what a window that was just made is for. `loading` reads the settings.
    public func begin(_ start: WindowStart, launchPath: String?, loading: Task<Void, Never>) async {
        switch start.step(launchPath: launchPath) {
        case .welcome:
            break
        case .folders(let folderPaths), .workspaceFile(_, let folderPaths):
            // The book has them as this window's already.
            await open(folderPaths: folderPaths, isOwn: true)
        case .launch(let folderPath):
            await open(folderPath: folderPath)
        case .session:
            await loading.value
            await openSession()
        }
        // It could not be opened: the next start shows the welcome screen, not the same error again.
        if store.folders.isEmpty, store.openingFolder == nil {
            tell()
        }
    }

    private func openSession() async {
        for step in settings.state.sessionSteps {
            // A workspace file is passed over: the folders it had are the next step.
            if case .folders(let folderPaths) = step, await open(folderPaths: folderPaths, isOwn: false) {
                return
            }
        }
    }

    /// The first one: a window has one folder until part 8.
    @discardableResult
    private func open(folderPaths: [String], isOwn: Bool) async -> Bool {
        guard let folderPath = folderPaths.first else {
            return false
        }
        return await open(folderPath: folderPath, isOwn: isOwn)
    }

    /// Opens a folder here, unless another window shows it. True when it is open and read.
    @discardableResult
    public func open(folderPath: String) async -> Bool {
        await open(folderPath: folderPath, isOwn: false)
    }

    private func open(folderPath: String, isOwn: Bool) async -> Bool {
        requests += 1
        let request = requests
        if !isOwn {
            let wanted = WindowContent(folderPaths: [folderPath])
            // Without an answer it opens here.
            let owner = try? await client.windowOwner(of: wanted, besides: windowLabel)
            guard request == requests, !isClosed else {
                return false
            }
            if let owner {
                focus(owner)
                return false
            }
        }
        return await store.open(folderPath: folderPath)
    }

    /// Close Folder: the next start shows the welcome screen.
    public func closeFolder() {
        requests += 1
        store.close()
        foldersChanged()
    }

    /// The core's answer for a new window with this in it; nil when it could not be opened, which this window says.
    public func openWindow(_ content: WindowContent) async -> WindowOpened? {
        do {
            let opened = try await client.openWindow(content, from: windowLabel)
            store.resolve(.newWindow)
            return opened
        } catch {
            store.report(.newWindow, title: "Could not open a new window", error)
            return nil
        }
    }

    /// Returns when the core knows what the window shows.
    public func finish() async {
        await telling?.value
    }

    /// The window closes. What it still opens is dropped.
    public func close() {
        isClosed = true
        store.close()
    }

    private func foldersChanged() {
        guard !isClosed else {
            return
        }
        let folderPaths = content.folderPaths
        settings.update { state in
            state.lastSession = folderPaths
            state.lastSessionFile = nil
            state.isSessionRecorded = true
        }
        tell()
    }

    private func tell() {
        guard !isClosed else {
            return
        }
        let (content, title) = (self.content, WindowTitle.text(workspaceName: store.folders.first?.name))
        showTitle(title)
        telling = Task { [client, windowLabel, before = telling] in
            await before?.value
            // Only the next start would miss it.
            try? await client.windowShown(content, title: title, window: windowLabel)
        }
    }
}
