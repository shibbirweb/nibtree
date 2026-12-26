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
    /// Someone agreed to lose what is not saved: leaving does not keep it.
    @ObservationIgnored var isDiscarding = false
    @ObservationIgnored var leaveLimit = Duration.seconds(2)
    var workspace: WorkspaceStore { host.workspace }
    var tabs: TabsStore { host.tabs }
    var settings: SettingsStore { host.settings }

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

    private func tabsChanged() {
        watch()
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
        if let shown {
            open(shown)
        }
    }

    /// The store of a tab that shows, or that has to be saved.
    private func open(_ tabPath: String) {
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
        lastShown = lastShown.map { moves.moved($0) ?? $0 }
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

    /// Files may be others on disk. The one that shows is read again, the others once they show.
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
        if let shown = tabs.shown.flatMap({ file(at: $0) }), shown.isStale {
            Task {
                await shown.refresh()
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

    // MARK: Commands

    /// File > Save, for the tab that shows.
    public func save() async {
        guard let shown = tabs.shown else {
            return
        }
        if let file = file(at: shown) {
            await file.save()
        } else {
            await untitled(at: shown)?.save()
        }
    }

    /// File > Save All. Each Untitled text asks for its place, one after the other.
    public func saveAll() async {
        let dirty = tabs.all.filter(\.isDirty).map(\.path)
        for tabPath in dirty {
            // One with a kept text that did not show yet.
            open(tabPath)
        }
        let saves = dirty.compactMap { file(at: $0) }.map { file in
            Task { await file.save(isQuiet: true) }
        }
        var count = 0
        for save in saves {
            count += await save.value ? 1 : 0
        }
        for text in dirty.compactMap({ untitled(at: $0) }) {
            count += await text.save() ? 1 : 0
        }
        if count > 0 {
            host.tell(.success, count == 1 ? "Saved 1 file" : "Saved \(count) files")
        }
    }

    /// File > Revert File.
    public func revert() async {
        guard let shown = tabs.shown else {
            return
        }
        if let file = file(at: shown) {
            await file.revert()
        } else {
            await untitled(at: shown)?.revert()
        }
    }

    /// Copies a file's path in its workspace folder.
    public func copyPath(of filePath: String) {
        let path = host.folder(of: filePath).map { WorkspacePaths.relative(to: $0, filePath) } ?? filePath
        if tabs.copyText(path) {
            host.tell(.success, "Copied relative path")
        } else {
            host.tell(.error, "Could not copy")
        }
    }

    private func followSettings() {
        withObservationTracking {
            _ = (settings.preferences[Preferences.tabSize], settings.preferences[Preferences.detectIndentation])
        } onChange: { [weak self] in
            Task { @MainActor [weak self] in
                self?.followSettings()
            }
        }
        for editor in files.values.map(\.editor) + untitled.values.map(\.editor) {
            editor.readIndent(settings.preferences)
        }
    }
}
