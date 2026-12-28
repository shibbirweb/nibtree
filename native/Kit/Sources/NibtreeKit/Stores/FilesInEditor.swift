import Observation

/// What is behind the tabs of a window: a store for each file and each Untitled text that was shown. One is made when
/// its tab first shows, and goes when its last tab closes.
@MainActor
@Observable
public final class FilesInEditor {
    public let unsaved: UnsavedStore
    private(set) var files: [PathKey: FileStore] = [:]
    private(set) var untitled: [PathKey: UntitledStore] = [:]

    let host: EditorHost
    /// The files the core was told last, and the calls that tell it, one after the other.
    @ObservationIgnored private var watched: [String] = []
    @ObservationIgnored private var telling: Task<Void, Never>?
    /// The tab that showed last, which is left when another one shows.
    @ObservationIgnored private var lastShown: String?
    /// The group that had the keyboard last.
    @ObservationIgnored private var lastGroup = 0
    /// The text that gets the keyboard, once it is on the screen.
    @ObservationIgnored var coming = ComingText()
    @ObservationIgnored var sleep = TabSleep()
    /// Gives the strip of a group the keyboard, which the app does.
    @ObservationIgnored public var focusStrip: (_ groupId: Int) -> Void = { _ in }
    /// Someone agreed to lose what is not saved: leaving does not keep it.
    @ObservationIgnored var isDiscarding = false
    /// How long leaving waits for a save, and then for the texts that are kept.
    @ObservationIgnored var leaveLimit = Duration.seconds(2)
    @ObservationIgnored var keepLimit = Duration.seconds(2)
    var workspace: WorkspaceStore { host.workspace }
    var tabs: TabsStore { host.tabs }
    var settings: SettingsStore { host.settings }
    /// Who may take the keyboard of the window; the app fills it in.
    public var keyboard: WindowKeyboard { host.keyboard }

    public convenience init(tabs: TabsStore, makeText: @escaping OpenEditor.MakeText) {
        self.init(tabs: tabs, unsaved: UnsavedStore(client: tabs.workspace.client), makeText: makeText)
    }

    init(tabs: TabsStore, unsaved: UnsavedStore, makeText: @escaping OpenEditor.MakeText) {
        self.unsaved = unsaved
        host = EditorHost(
            workspace: tabs.workspace, settings: tabs.settings, tabs: tabs, unsaved: unsaved, makeText: makeText)
        unsaved.isOn = { [settings = tabs.settings] in settings.preferences[Preferences.rememberUnsaved] }
        unsaved.tell = { [workspace = tabs.workspace] in workspace.tell($0) }
        serve(tabs)
        followSettings()
        checkForSleep()
    }

    /// `askWhere` asks where to save a text, from a folder and with a name.
    public func connect(
        dialogs: WindowDialogs, askWhere: @escaping @MainActor (_ folder: String?, _ name: String) async -> String?
    ) {
        host.dialogs = dialogs
        host.askWhere = askWhere
    }

    private func serve(_ tabs: TabsStore) {
        tabs.editors.changed = { [weak self] in self?.tabsChanged() }
        tabs.editors.focus = { [weak self] in self?.focus($0) }
        tabs.editors.closed = { [weak self] in self?.closed($0) }
        tabs.editors.left = { [weak self] in self?.left() }
        tabs.editors.followed = { [weak self] in self?.follow($0) }
        tabs.editors.position = { [weak self] in self?.position(of: $0) }
        tabs.editors.name = { [weak self] in self?.unsaved.titles[$0] }
        tabs.editors.kept = { [weak self] in await self?.keptTabs(of: $0, known: $1) ?? [] }
        tabs.editors.opened = { [weak self] in self?.unsaved.open($0) }
        tabs.editors.renamed = { [weak self] in self?.workspaceRenamed($0) }
        tabs.editors.mayLeave = { [weak self] in
            let isOne = self?.workspace.folders.count == 1
            return await self?.mayLeave("Close the \(isOne ? "folder" : "workspace")") ?? true
        }
        tabs.editors.touched = { [weak self] in self?.touched($0) }
        tabs.editors.remembers = { [weak self] in self?.remembers ?? false }
    }

    var remembers: Bool { settings.preferences[Preferences.rememberUnsaved] }

    // MARK: Looking

    public func file(at tabPath: String) -> FileStore? { files[PathKey(tabPath)] }

    public func untitled(at tabPath: String) -> UntitledStore? { untitled[PathKey(tabPath)] }

    /// The editor of a tab with a text.
    public func editor(of tabPath: String?) -> OpenEditor? {
        tabPath.flatMap { file(at: $0)?.editor ?? untitled(at: $0)?.editor }
    }

    private func position(of tabPath: String) -> TabPosition? {
        file(at: tabPath)?.position ?? untitled(at: tabPath)?.position()
    }

    // MARK: The tabs

    private var editors: [OpenEditor] { files.values.map(\.editor) + untitled.values.map(\.editor) }

    private func tabsChanged() {
        watch()
        let groups = tabs.groups
        let hadKeyboard = editors.contains { $0.hasKeyboard }
        let isOther = tabs.shown.map { PathKey($0) } != lastShown.map { PathKey($0) }
        leaveLastShown()
        for active in groups.groups.compactMap(\.active) {
            open(active)
        }
        for file in files.values {
            host.settle(file.editor, of: file.path)
        }
        for text in untitled.values {
            host.settle(text.editor, of: text.path)
        }
        tellPlace()
        sleep.note(shown: groups.groups.compactMap(\.active).map { PathKey($0) }, at: .now)
        guard groups.focused.id != lastGroup || isOther else {
            return
        }
        lastGroup = groups.focused.id
        // A click on a tab, or a group that closed: what is typed must not go to a text of another tab or group.
        if hadKeyboard, editor(of: groups.focused.active)?.panes[lastGroup]?.hasKeyboard != true {
            expectText()
            focus(lastGroup)
        }
    }

    private func leaveLastShown() {
        let shown = tabs.shown
        guard shown.map({ PathKey($0) }) != lastShown.map({ PathKey($0) }) else {
            return
        }
        if let left = lastShown.flatMap({ file(at: $0) }) {
            Task {
                await left.autoSave(.focus)
            }
        }
        lastShown = shown
    }

    /// Gives a group the keyboard: the text it shows, also one that is still read, else its strip.
    private func focus(_ groupId: Int) {
        guard let active = tabs.groups[groupId]?.active else {
            return
        }
        let isRead = file(at: active).map { $0.details != nil || $0.problem != nil } ?? true
        if let editor = editor(of: active), editor.text != nil || !isRead {
            editor.focus(in: groupId)
        } else {
            focusStrip(groupId)
        }
    }

    /// The store of a tab that shows, or that has to be saved.
    func open(_ tabPath: String) {
        let key = PathKey(tabPath)
        switch TabKind(of: tabPath) {
        case .file:
            if let file = files[key] {
                if file.isStale {
                    Task {
                        await file.refresh()
                    }
                }
            } else if !FileLanguage.isMedia(tabPath) {
                let file = FileStore(path: tabPath, host: host)
                files[key] = file
                file.start()
            }
        case .untitled:
            if untitled[key] == nil {
                let text = UntitledStore(path: tabPath, host: host)
                untitled[key] = text
                text.start()
            }
        case .commit, .git, .branch, .terminal, .compare: break
        }
    }

    private func closed(_ tabPaths: [String]) {
        for key in tabPaths.map({ PathKey($0) }) {
            files.removeValue(forKey: key)?.close()
            untitled.removeValue(forKey: key)?.close()
        }
        unsaved.discard(tabPaths)
        unsaved.forgetTitles(of: tabPaths)
    }

    private func follow(_ moves: PathIndex<String>) {
        for (key, file) in files {
            if let newPath = moves.moved(key.path) {
                files[key] = nil
                file.follow(to: newPath)
                files[PathKey(newPath)] = file
            }
        }
        host.places.followed(moves)
        lastShown = lastShown.map { moves.moved($0) ?? $0 }
        sleep.follow { key in moves.moved(key.path).map { PathKey($0) } ?? key }
    }

    /// The tab stays, and opens the file again at this place.
    func putToSleep(_ key: PathKey) {
        guard let file = files.removeValue(forKey: key) else {
            return
        }
        if let position = file.position {
            tabs.note(position, of: file.path)
        }
        file.close()
    }

    // MARK: The disk

    /// Tells the core which files are open, so that it watches them also where git ignores them.
    private func watch() {
        let open = Set(tabs.all.map(\.path).filter { TabKind.isFile($0) }.map { PathKey($0) }).map(\.path).sorted()
        guard !open.elementsEqual(watched, by: { WorkspacePaths.isSame($0, $1) }) else {
            return
        }
        watched = open
        let (client, windowLabel) = (workspace.client, workspace.windowLabel)
        telling = Task { [before = telling] in
            await before?.value
            // Without it only ignored files do not follow the disk.
            try? await client.watchOpenFiles(open, window: windowLabel)
        }
    }

    /// Files may be others on disk. The ones that show are read again, the others once they do.
    private func touched(_ touched: TouchedFiles) {
        for file in files.values where Self.concerns(touched, file.path, workspace.repositories) {
            file.isStale = true
        }
        readShown()
    }

    private static func concerns(_ touched: TouchedFiles, _ path: String, _ repositories: [RepoInfo]) -> Bool {
        switch touched {
        case .repository(let root):
            return WorkspacePaths.repository(for: path, in: repositories)?.root == root
        case .folder(let root):
            return WorkspacePaths.isInside(root, path)
                && WorkspacePaths.repository(for: path, in: repositories) == nil
        case .files(let paths):
            return paths.contains { WorkspacePaths.isSame($0, path) }
        }
    }

    private func readShown() {
        for file in tabs.groups.groups.compactMap(\.active).compactMap({ file(at: $0) }) where file.isStale {
            Task {
                await file.refresh()
            }
        }
    }

    /// The window has the keyboard again: another app may have written a file that nobody watches.
    public func windowBecameActive() {
        for file in files.values {
            file.isStale = true
        }
        readShown()
    }

    /// Another window or app has the keyboard now.
    public func windowLeft() {
        for file in files.values where file.isDirty {
            Task {
                await file.autoSave(.focus)
            }
        }
    }

    /// The workspace is gone, and every text that has to be kept is.
    func closeAll() {
        for file in files.values {
            file.close()
        }
        for text in untitled.values {
            text.close()
        }
        (files, untitled) = ([:], [:])
        lastShown = nil
        unsaved.close()
    }

    private func followSettings() {
        withObservationTracking {
            _ = (settings.preferences[Preferences.tabSize], settings.preferences[Preferences.detectIndentation])
        } onChange: { [weak self] in
            Task { @MainActor [weak self] in
                self?.followSettings()
            }
        }
        for editor in editors {
            editor.readIndent(settings.preferences)
        }
    }
}
