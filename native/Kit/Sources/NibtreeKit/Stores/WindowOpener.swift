/// Opens folders in a window. A folder belongs to one window at a time: one that is open elsewhere brings that window
/// to the front. What the window shows is told to the core, which saves it for the next start, and becomes the window's
/// title and the last session (`openForWindow` in `src/lib/App.svelte`, `replaceWorkspace` in `repo.svelte.ts`).
@MainActor
public final class WindowOpener {
    /// Brings the window with this label to the front. False when there is none: the core's book may still have a
    /// window of the last session that this start never made.
    public var focus: (String) -> Bool = { _ in false }
    public var showTitle: (String) -> Void = { _ in }

    private let client: CoreClient
    private let windowLabel: String
    private let store: WorkspaceStore
    private let settings: SettingsStore
    private var isClosed = false
    /// The settings on their way: what is remembered in a list before they are here would replace the list.
    private var reading: Task<Void, Never>?
    /// What is on its way to the core, one after the other, so that the last word stays the last one.
    private var telling: Task<Void, Never>?

    public init(client: CoreClient, windowLabel: String, store: WorkspaceStore, settings: SettingsStore) {
        self.client = client
        self.windowLabel = windowLabel
        self.store = store
        self.settings = settings
        store.didChangeFolders = { [weak self] change in
            self?.foldersChanged(change)
        }
        store.mayOpen = { [weak self] content in
            await self?.isFree(content) ?? false
        }
        store.rememberedRepository = { [weak settings] workspaceId in
            settings?.state.activeRepositories[workspaceId]
        }
        store.rememberRepository = { [weak settings] workspaceId, repoRoot in
            settings?.update { $0.activeRepositories[workspaceId] = repoRoot }
        }
    }

    /// What the window shows now.
    public var content: WindowContent {
        WindowContent(folderPaths: store.folders.map(\.root), workspaceFile: store.workspaceFile)
    }

    /// Opens what a window that was just made is for. `loading` reads the settings, which know the last session and
    /// the active repository of each workspace.
    public func begin(_ start: WindowStart, launchPath: String?, loading: Task<Void, Never>) async {
        reading = loading
        let step = start.step(launchPath: launchPath)
        let openings = store.openings
        await loading.value
        // Someone may have opened something meanwhile.
        if !isClosed, openings == store.openings {
            await take(step)
        }
        // It could not be opened: the next start shows the welcome screen, not the same error again.
        if store.folders.isEmpty, store.openingCard == nil {
            tell()
        }
    }

    private func take(_ step: StartStep) async {
        switch step {
        case .welcome:
            break
        case .folders(let folderPaths):
            // The book has them as this window's already.
            await store.open(folderPaths: folderPaths, isOwn: true)
        case .workspaceFile(let filePath, _):
            await store.openWorkspaceFile(filePath: filePath, isOwn: true)
        case .launch(let path) where WorkspaceFileName.isWorkspaceFile(path):
            await store.openWorkspaceFile(filePath: path)
        case .launch(let folderPath):
            await store.open(folderPath: folderPath)
        case .session:
            await openSession()
        }
    }

    private func openSession() async {
        // A workspace file that is gone is still told when its folders open instead.
        var failures: [WorkspaceProblem] = []
        for step in settings.state.sessionSteps {
            let openings = store.openings
            let isOpen =
                switch step {
                case .workspaceFile(let filePath): await store.openWorkspaceFile(filePath: filePath)
                case .folders(let folderPaths): await store.open(folderPaths: folderPaths)
                }
            // Someone opened something else meanwhile.
            if isClosed || store.openings != openings + 1 {
                return
            }
            for failure in failures {
                store.report(failure)
            }
            if isOpen {
                return
            }
            failures = store.problems.filter(\.isOfOpening)
        }
    }

    /// Opens a folder here, unless another window shows it. True when it is open and read.
    @discardableResult
    public func open(folderPath: String) async -> Bool {
        await store.open(folderPath: folderPath)
    }

    /// Whether no other window shows this. One that does comes to the front.
    private func isFree(_ content: WindowContent) async -> Bool {
        let openings = store.openings
        // Without an answer it opens here. Something newer was asked for meanwhile: the store drops this one.
        guard let owner = try? await client.windowOwner(of: content, besides: windowLabel), !isClosed,
            openings == store.openings
        else {
            return true
        }
        return !focus(owner)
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

    private func foldersChanged(_ change: FolderChange) {
        guard !isClosed else {
            return
        }
        let content = self.content
        if let reading, !settings.isLoaded {
            Task {
                await reading.value
                remember(content, after: change)
            }
        } else {
            remember(content, after: change)
        }
        tell()
    }

    private func remember(_ content: WindowContent, after change: FolderChange) {
        settings.update { state in
            if change == .opened, content.workspaceFile == nil, content.folderPaths.count == 1 {
                state.rememberFolder(content.folderPaths[0])
            }
            state.rememberSession(content)
        }
    }

    private func tell() {
        guard !isClosed else {
            return
        }
        let (content, title) = (self.content, WindowTitle.text(workspaceName: store.workspace?.name))
        showTitle(title)
        telling = Task { [client, windowLabel, before = telling] in
            await before?.value
            // Only the next start would miss it.
            try? await client.windowShown(content, title: title, window: windowLabel)
        }
    }
}
