import Observation

/// The tabs of a window's editor area (the parts about tabs of `src/lib/stores/repo.svelte.ts`). Every change goes
/// through `apply`: pinned tabs stay first, closed ones can be opened again, and the tabs are saved for the next start.
@MainActor
@Observable
public final class TabsStore {
    public private(set) var groups = EditorGroups()
    /// The tab on the screen. Apart from `groups`, so that what only looks at it is not drawn for every other change.
    public private(set) var shown: String?
    /// The same when it is a file: the one in the editor.
    public private(set) var shownFile: String?
    var closedTabs = ClosedTabs()
    /// The tabs of the last time are on their way.
    var isRestoring = false

    @ObservationIgnored public var dialogs = WindowDialogs()
    /// Puts a text on the clipboard; false when it did not take it.
    @ObservationIgnored public var copyText: (String) -> Bool = { _ in false }
    /// Returns once the settings are here, which hold the saved tabs.
    @ObservationIgnored public var settingsRead: @MainActor () async -> Void = {}
    /// Another tab shows, by an open, a click or a close.
    @ObservationIgnored var didShow: (_ filePath: String?) -> Void = { _ in }
    /// The files behind the tabs, which `FilesInEditor` fills.
    @ObservationIgnored var editors = Editors()
    /// The first group shows the Diff tab or the Log, so it stays without tabs of its own (parts 31 and 35).
    @ObservationIgnored var keepsFirstGroup: () -> Bool = { false }
    @ObservationIgnored private var closedListeners: [([String]) -> Void] = []

    let workspace: WorkspaceStore
    let settings: SettingsStore
    @ObservationIgnored let saveDelay: Duration

    /// When each tab was on the screen last, by a number that grows.
    @ObservationIgnored var lastUsed: [PathKey: Int] = [:]
    @ObservationIgnored private var uses = 0
    /// Where the caret is in each file, a moment after it moved.
    @ObservationIgnored var positions: [PathKey: TabPosition] = [:]
    /// Counts the changes, to see that nothing happened while something was read.
    @ObservationIgnored var changes = 0
    /// Closes that wait for an answer.
    @ObservationIgnored var asking: Set<PendingClose> = []
    @ObservationIgnored var saving: Task<Void, Never>?
    /// The tabs as the file has them, or as they opened from it: they are written once they differ.
    @ObservationIgnored var saved: SavedTabs?

    public convenience init(workspace: WorkspaceStore, settings: SettingsStore) {
        self.init(workspace: workspace, settings: settings, saveDelay: .seconds(1))
    }

    init(workspace: WorkspaceStore, settings: SettingsStore, saveDelay: Duration) {
        self.workspace = workspace
        self.settings = settings
        self.saveDelay = saveDelay
        workspace.tabs.willLeave = { [weak self] in self?.leave() }
        workspace.tabs.changed = { [weak self] change in self?.foldersChanged(change) }
        workspace.tabs.mayLeave = { [weak self] in await self?.editors.mayLeave() ?? true }
        workspace.tabs.touched = { [weak self] in self?.editors.touched($0) }
        workspace.tabs.mayRemove = { [weak self] folderRoot in
            await self?.close(with: folderRoot) ?? true
        }
        followSplitSetting()
    }

    /// Lets the Files panel open files here, and has it follow the tab that shows.
    public func serve(_ files: FilesStore) {
        files.openFile = { [weak self] path, pin in self?.openFile(path, pin: pin) }
        files.openToSide = { [weak self] in self?.openToSide($0) }
        files.host.tabs.openedFile = { [weak self] in self?.shownFile }
        files.host.tabs.unsaved = { [weak self] entryPaths in self?.unsaved(under: entryPaths) ?? [] }
        files.host.tabs.follow = { [weak self] moves in self?.follow(moves) }
        files.host.tabs.close = { [weak self] entryPaths in self?.close(under: entryPaths) }
        didShow = { [weak files] path in files?.follow(openedFile: path) }
    }

    /// Hears of tabs that closed, however they did. Whoever has something behind a tab, such as a terminal, ends it.
    public func onClosed(_ listener: @escaping ([String]) -> Void) {
        closedListeners.append(listener)
    }

    // MARK: Looking

    /// Every tab once.
    public var all: [EditorTab] { groups.allTabs }
    public var closedCount: Int { closedTabs.tabs.count }

    public func isPinned(_ tabPath: String?) -> Bool {
        guard let key = tabPath.map({ PathKey($0) }) else {
            return false
        }
        return all.contains { $0.key == key && $0.isPinned }
    }

    /// The files with edits that are not saved which are one of these entries or lie in one.
    func unsaved(under entryPaths: [String]) -> [String] {
        let entries = PathIndex(of: entryPaths)
        return all.filter { $0.isDirty && TabKind.isFile($0.path) && entries.holds($0.path) }.map(\.path)
    }

    // MARK: Changing

    /// Puts other groups on the screen. `tells` is false when only a path changed or files went away: then the Files
    /// panel has a selection of its own to set.
    func apply(_ changed: EditorGroups, tells: Bool = true) {
        var next = changed
        next.change(nil) { $0.putPinnedFirst() }
        next.dropEmpty(keepsFirst: keepsFirstGroup())
        let closed = groups.closed(in: next)
        for tab in closed {
            positions[tab.key] = editors.position(tab.path) ?? positions[tab.key]
        }
        remember(closed)
        put(next, tells: tells)
        for key in closed.map(\.key) {
            lastUsed[key] = nil
            positions[key] = nil
        }
        editors.closed(closed.map(\.path))
        tellClosed(closed.map(\.path))
        saveSoon()
    }

    /// The same by a change of the groups; nothing happens when it leaves them as they are.
    func edit(tells: Bool = true, _ change: (inout EditorGroups) -> Void) {
        var next = groups
        change(&next)
        if next != groups {
            apply(next, tells: tells)
        }
    }

    /// Shows groups without saving them.
    func put(_ next: EditorGroups, tells: Bool = true) {
        changes += 1
        if next != groups {
            groups = next
        }
        defer { editors.changed() }
        let active = next.focused.active
        if let active {
            use(active)
        }
        guard active.map({ PathKey($0) }) != shown.map({ PathKey($0) }) else {
            return
        }
        shown = active
        let file = active.flatMap { TabKind.isFile($0) ? $0 : nil }
        if file.map({ PathKey($0) }) != shownFile.map({ PathKey($0) }) {
            shownFile = file
        }
        if tells {
            didShow(file)
        }
    }

    func use(_ tabPath: String) {
        uses += 1
        lastUsed[PathKey(tabPath)] = uses
    }

    func tellClosed(_ tabPaths: [String]) {
        guard !tabPaths.isEmpty else {
            return
        }
        for listener in closedListeners {
            listener(tabPaths)
        }
    }

    /// For Reopen Closed Tab. A terminal's shell is gone and a text without a file was thrown away.
    private func remember(_ closed: [EditorTab]) {
        closedTabs.push(
            closed.compactMap { tab -> ClosedTab? in
                switch TabKind(of: tab.path) {
                case .terminal, .untitled: return nil
                case .file, .commit, .git, .branch, .compare: break
                }
                guard let side = groups.place(of: tab.path), let index = groups.groups[side].strip.index(of: tab.path)
                else {
                    return nil
                }
                return ClosedTab(
                    path: tab.path, index: index, isPreview: tab.isPreview, isPinned: tab.isPinned,
                    position: positions[tab.key], side: side)
            })
    }

    // MARK: Opening

    /// Opens a file: in the preview tab, or with `pin` in a tab that stays. A tab it has already comes to the front.
    public func openFile(_ path: String, pin: Bool = false) {
        open(path, in: groups.target(of: path), pin: pin, isLimited: true)
    }

    /// Opens a tab that is no file, a commit for example. It stays, as nobody opens one in passing.
    public func openOther(_ tabPath: String) {
        open(tabPath, in: groups.target(of: tabPath), pin: true, isLimited: false)
    }

    /// A click on a tab.
    public func activate(_ tabPath: String, in groupId: Int) {
        open(tabPath, in: groupId, pin: false, isLimited: false)
    }

    /// Only a new file meets the tab limit.
    func open(_ tabPath: String, in groupId: Int, pin: Bool, isLimited: Bool) {
        guard !workspace.folders.isEmpty else {
            return
        }
        let isNew = groups[groupId].map { !$0.strip.has(tabPath) } ?? true
        var next = groups
        next.open(tabPath, in: groupId, pin: pin)
        if isNew, isLimited {
            next.apply(limit: limit, lastUsed: lastUsed, kept: tabPath)
        }
        apply(next)
    }

    var limit: Int { settings.preferences[Preferences.tabLimit] }

    /// Next Tab is 1, Previous Tab -1: round the strip that has the keyboard.
    public func step(_ step: Int) {
        let group = groups.focused
        if let next = group.strip.neighbor(of: shown, step: step) {
            activate(next, in: group.id)
        }
    }

    // MARK: Tabs that stay open

    /// Keep Open, or a double click: a preview tab becomes one that stays.
    public func keep(_ tabPath: String, in groupId: Int? = nil) {
        edit { groups in groups.change(groupId) { $0.keep(tabPath) } }
    }

    /// Pin Tab and Unpin Tab, wherever the tab is open.
    public func setPinned(_ tabPath: String, _ isPinned: Bool) {
        edit { groups in groups.change(nil) { $0.setPinned(tabPath, isPinned) } }
    }

    /// A tab was dragged from one place of its strip to another, and shows then.
    public func move(from index: Int, to place: Int, in groupId: Int) {
        guard let tabs = groups[groupId]?.tabs, tabs.indices.contains(index) else {
            return
        }
        let tabPath = tabs[index].path
        // The strip counts places, a move counts the gaps between the tabs as they were.
        edit { groups in groups.change(groupId) { $0.move(tabPath, toGap: place > index ? place + 1 : place) } }
        activate(tabPath, in: groupId)
    }

    /// The editor says whether a file has edits that are not saved.
    public func setDirty(_ tabPath: String, _ isDirty: Bool) {
        edit { groups in groups.change(nil) { $0.setDirty(tabPath, isDirty) } }
    }

    // MARK: Files that changed their place

    /// Files were renamed or moved: their tabs follow, and so does what is known of them.
    func follow(_ moves: [WorkspacePaths.Move]) {
        let index = PathIndex(moves)
        var next = groups
        next.change(nil) { $0.follow(index) }
        guard next != groups else {
            return
        }
        let moved = { (key: PathKey) in index.moved(key.path).map { PathKey($0) } ?? key }
        lastUsed = Dictionary(lastUsed.map { (moved($0.key), $0.value) }, uniquingKeysWith: { max($0, $1) })
        positions = Dictionary(positions.map { (moved($0.key), $0.value) }, uniquingKeysWith: { first, _ in first })
        editors.followed(index)
        // Not `apply`: the old paths did not close.
        put(next, tells: false)
        saveSoon()
    }

    /// Files went to the Trash. Nobody is asked: the Files panel refuses that while one of them is not saved. One that
    /// got edits while they went keeps its tab, and its text with it.
    func close(under entryPaths: [String]) {
        let entries = PathIndex(of: entryPaths)
        let closing = all.filter { !$0.isDirty && TabKind.isFile($0.path) && entries.holds($0.path) }.map(\.path)
        edit(tells: false) { groups in groups.change(nil) { $0.close(closing) } }
    }
}
