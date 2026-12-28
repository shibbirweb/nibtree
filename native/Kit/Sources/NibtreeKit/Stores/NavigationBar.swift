import Observation

/// The Navigation Bar of a window while one of its lists is open (`NavigationBar.svelte` and `navBarStore.svelte.ts`):
/// the crumbs, the list of one of them, and what is typed there. There is a bar over each file, but one list at a time.
@MainActor
@Observable
public final class NavigationBar {
    public enum Place: Hashable, Sendable {
        /// The bar of this group, over its file or its screen without tabs.
        case group(Int)
        /// A bar of its own over the group, which shows none.
        case floating(Int)
    }

    /// Whose list is open; nil for none.
    public private(set) var place: Place?
    /// What the bar leads to, or led to before someone went through the lists.
    public private(set) var target = Target()
    public internal(set) var crumbs: [FileCrumb] = []
    /// The crumb with the list.
    public private(set) var openIndex = 0
    public var query = "" {
        didSet {
            if query != oldValue {
                fill()
                selected = 0
            }
        }
    }
    public var selected = 0
    public private(set) var entries: [NavEntry] = []
    /// The folder is read. The rows of the one before stay until then, but nothing can be picked: keys have to wait.
    public private(set) var isLoading = false
    /// Changes with each bar that opens: the next one is another view.
    public private(set) var turn = 0
    /// Whoever had the keyboard gets it back when the list goes.
    public private(set) var returnsKeyboard = false

    /// What a bar leads to.
    public struct Target: Hashable, Sendable {
        public var path: PathKey?
        public var isDirectory = true
    }

    /// Something in front of the window waits for an answer.
    @ObservationIgnored public var isCovered: () -> Bool = { false }
    /// Opens Search Everywhere on Files with a text.
    @ObservationIgnored public var search: (_ text: String) -> Void = { _ in }
    /// The colors of git, as the Files panel has them.
    @ObservationIgnored public var tones: () -> WorkspaceTones = { WorkspaceTones(repos: []) }
    /// Search Everywhere opens in a moment.
    @ObservationIgnored var isLeadingToSearch = false
    /// The turn of the list that is in the window, also for a moment after it closed.
    @ObservationIgnored private var drawn: Int?
    /// Counts the reads: a late answer is for a list that is gone.
    @ObservationIgnored public private(set) var reads = 0
    private var listing = NavListing()
    var rows: [NavRow] = []
    let texts: FilesInEditor

    private var workspace: WorkspaceStore { texts.workspace }
    private var tabs: TabsStore { texts.tabs }

    public init(texts: FilesInEditor) {
        self.texts = texts
    }

    public var isOpen: Bool { place != nil }

    /// Keys that come now are for a list that is not in the window yet.
    public var isOnItsWay: Bool { (isOpen && drawn != turn) || isLeadingToSearch }

    // MARK: What the bars show

    /// The file that a group shows, else the active repository.
    public func target(of group: EditorGroup) -> Target {
        if let active = group.active, TabKind.isFile(active) {
            return Target(path: PathKey(active), isDirectory: false)
        }
        return Target(path: workspace.activeRepository.map { PathKey($0.root) })
    }

    public func crumbs(of target: Target) -> [FileCrumb] {
        workspace.crumbs(of: target.path?.path, isDirectory: target.isDirectory)
    }

    /// Whether the list that is open belongs to this bar.
    public func isOpen(in place: Place, for target: Target) -> Bool {
        self.place == place && self.target == target
    }

    /// Whether a group has a bar of its own: over a file, and over the screen without tabs.
    private func hasBar(_ group: EditorGroup) -> Bool {
        let preferences = texts.settings.preferences
        guard preferences[Preferences.fileToolbar] != .none, preferences[Preferences.fileToolbarBreadcrumbs] else {
            return false
        }
        return group.active.map { texts.file(at: $0) != nil } ?? group.tabs.isEmpty
    }

    public var message: String {
        NavEntry.message(isLoading: isLoading, error: listing.error, query: query, count: entries.count)
    }
    public var hasError: Bool { listing.error != nil }
    public var note: String { listing.isTruncated ? "Only the first 5000 entries are shown" : "" }
    /// The name of the folder whose list is open.
    public var listedName: String { listed?.name ?? "" }

    private var listed: FileCrumb? {
        let index = crumbs.listedIndex(of: openIndex)
        return crumbs.indices.contains(index) ? crumbs[index] : nil
    }

    // MARK: Opening

    /// Edit > Jump to Navigation Bar: the bar of the group with the keyboard, else one that floats over it.
    public func jump() {
        guard !workspace.folders.isEmpty, !isOpen, !isCovered() else {
            return
        }
        let group = tabs.groups.focused
        begin(hasBar(group) ? .group(group.id) : .floating(group.id), target(of: group))
        open(at: crumbs.openingIndex)
    }

    /// A click on a crumb: its list, or none when it is open already.
    public func press(_ index: Int, in place: Place, for target: Target) {
        if !isOpen(in: place, for: target) {
            guard !isCovered() else {
                return
            }
            begin(place, target)
        } else if index == openIndex {
            close(returningKeyboard: true)
            return
        }
        open(at: index)
    }

    private func begin(_ place: Place, _ target: Target) {
        turn += 1
        (self.place, self.target, returnsKeyboard) = (place, target, false)
        (listing, rows, entries) = (NavListing(), [], [])
        crumbs = crumbs(of: target)
    }

    /// Opens the list of a crumb on an entry: by itself the next crumb.
    func open(at index: Int) {
        openIndex = index
        query = ""
        let selectedPath = crumbs.selectedPath(at: index)
        reads += 1
        isLoading = false
        guard let listed else {
            return
        }
        guard listed.kind != .workspace else {
            let folders = NavItem.all(workspace.folders, repoRoots: workspace.repositories.map(\.root))
            take(NavListing(items: folders), selecting: selectedPath)
            return
        }
        isLoading = true
        Task { [reads = self.reads] in
            let listing = await NavListing.read(listed, in: workspace)
            if reads == self.reads, isOpen {
                take(listing, selecting: selectedPath)
            }
        }
    }

    private func take(_ listing: NavListing, selecting path: String?) {
        self.listing = listing
        isLoading = false
        fill()
        // What was typed meanwhile starts on its best match.
        selected = SettingValues.trimmed(query).isEmpty ? NavRow.index(of: path, in: rows) : 0
    }

    private func fill() {
        rows = NavRow.rows(listing.items, query: query)
        let tones = tones()
        entries = NavEntry.all(rows, query: query, isReady: !isLoading && !hasError) { tones.tone(of: $0) }
    }

    // MARK: Closing

    /// Escape: first what is typed goes, then the list.
    public func escape() {
        if query.isEmpty {
            close(returningKeyboard: true)
        } else {
            query = ""
        }
    }

    /// The bar shows the path of the file again. After a pick and a press elsewhere the keyboard is not given back.
    public func close(returningKeyboard: Bool = false) {
        guard isOpen else {
            return
        }
        returnsKeyboard = returningKeyboard
        place = nil
        reads += 1
        query = ""
        (isLoading, listing, rows, entries, crumbs) = (false, NavListing(), [], [], [])
        Task {
            await leave()
            texts.focusRefused()
        }
    }

    /// The bar with the list went, such as with its tab.
    public func barGone(_ place: Place, for target: Target) {
        if isOpen(in: place, for: target) {
            close()
        }
    }

    // MARK: The view

    /// The list is in the window and hears the keys.
    public func listAppeared(_ turn: Int) {
        drawn = turn
    }

    /// It is out of the window, and the keyboard is where it belongs.
    public func listWent(_ turn: Int) {
        if drawn == turn {
            drawn = nil
        }
    }

    /// Waits until the list is out of the window: it takes the keyboard with it when it goes.
    func leave() async {
        for _ in 0..<100 where !isOpen && drawn != nil {
            try? await Task.sleep(for: .milliseconds(5))
        }
    }
}
