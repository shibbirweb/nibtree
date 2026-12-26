import Observation

/// How many statuses of a folder that just opened are read.
public struct LoadingChanges: Hashable, Sendable {
    public let done: Int
    public let total: Int
}

/// What a window has open: its folders, the repositories in them with their statuses, and the active repository. It
/// follows changes on disk until it is closed. `src/lib/stores/repo.svelte.ts` without its tabs.
@MainActor
@Observable
public final class WorkspaceStore {
    /// At most this many statuses are read at once: each one reads a whole work tree.
    static let mostReadsAtOnce = 4

    public internal(set) var folders: [WorkspaceFolder] = []
    /// The workspace file the folders belong to. It follows them.
    public internal(set) var workspaceFile: String?
    /// Every repository of the folders, parents before children.
    public internal(set) var repositories: [RepoInfo] = []
    /// The latest status by repository root; none while the first one is read.
    public internal(set) var statuses: [String: RepoStatus] = [:]
    /// Nil when no folder holds a repository.
    public internal(set) var activeRepository: RepoInfo?
    /// Branches, tags and remotes of the active repository; nil while they are read.
    public internal(set) var refs: Refs?
    /// While folders are on their way: there is nothing else to show of them yet.
    public internal(set) var openingCard: OpeningProgress.Card?
    /// Nil once every status of a folder that opened is there.
    public internal(set) var loadingChanges: LoadingChanges?
    public internal(set) var problems: [WorkspaceProblem] = []

    /// How often HEAD, the index, entries or attributes of each repository may have changed. Edits of a file's content
    /// do not count.
    public internal(set) var treeVersions: [String: Int] = [:]
    /// How often entries were created, deleted or renamed, or ignore rules changed: what a folder lists may differ.
    public internal(set) var listingVersion = 0
    var running: [RunningWork] = []

    /// The background problems that were told and did not work again since.
    @ObservationIgnored var told: Set<WorkspaceProblem.Source> = []
    /// Hears what is told: what went well or wrong, and what is good to know.
    @ObservationIgnored public var onNote: (WorkspaceNote) -> Void = { _ in }
    /// Called when other folders or another file are open, before their statuses are read.
    @ObservationIgnored var didChangeFolders: (FolderChange) -> Void = { _ in }
    /// What the window's tabs have to do with it.
    @ObservationIgnored var tabs = Tabs()
    /// Asked before something opens: false when another window shows it.
    @ObservationIgnored var mayOpen: @MainActor (WindowContent) async -> Bool = { _ in true }
    /// The active repository a workspace had, by the workspace's id.
    @ObservationIgnored var rememberedRepository: (_ workspaceId: String) -> String? = { _ in nil }
    @ObservationIgnored var rememberRepository: (_ workspaceId: String, _ repoRoot: String) -> Void = { _, _ in }

    let client: CoreClient
    let windowLabel: String
    /// A clone or an init makes many events: the repositories are looked for once they stop.
    let scanDelay: Duration

    /// Changes with every workspace that opens or closes, not with a folder added to it or taken out. What was asked
    /// for before that is dropped when it answers.
    @ObservationIgnored var session = 0
    @ObservationIgnored var openings = 0
    @ObservationIgnored var scans = 0
    @ObservationIgnored var runs = 0
    @ObservationIgnored var reads = ReadQueue()
    @ObservationIgnored let slots = ReadSlots(WorkspaceStore.mostReadsAtOnce)
    /// The hash of each status held, so that an unchanged one is not sent again.
    @ObservationIgnored var statusHashes: [String: String] = [:]
    /// Counts events and reads, to tell which came first.
    @ObservationIgnored var clock = 0
    /// When the latest read of each repository's status began, and when the watcher told something, by `clock`.
    @ObservationIgnored var statusReadAt: [String: Int] = [:]
    @ObservationIgnored var watcherEventAt = 0
    /// How long a write waits for the watcher; a test waits less.
    @ObservationIgnored var writeDelay = RefreshPlan.watcherFallback
    @ObservationIgnored var listening: Task<Void, Never>?
    @ObservationIgnored var nextScan: Task<Void, Never>?

    public convenience init(client: CoreClient, windowLabel: String = CoreClient.mainWindow) {
        self.init(client: client, windowLabel: windowLabel, scanDelay: .seconds(1))
    }

    init(client: CoreClient, windowLabel: String, scanDelay: Duration) {
        self.client = client
        self.windowLabel = windowLabel
        self.scanDelay = scanDelay
    }

    /// The folders that are open; nil without one.
    public var workspace: OpenWorkspace? {
        folders.isEmpty ? nil : OpenWorkspace(folders: folders, file: workspaceFile)
    }

    /// The status of the active repository.
    public var activeStatus: RepoStatus? {
        activeRepository.flatMap { statuses[$0.root] }
    }

    /// Changed files across every repository.
    public var changeCount: Int {
        statuses.values.reduce(0) { $0 + $1.files.count }
    }

    /// How many of them have conflicts.
    public var conflictCount: Int {
        statuses.values.reduce(0) { $0 + $1.files.filter(\.conflicted).count }
    }

    /// The lines of a header menu as they are now. `recent` are the things that were open before.
    public func lines(of menu: HeaderMenu, recent: [RecentEntry] = []) -> [HeaderMenuLine] {
        guard let workspace else {
            return []
        }
        switch menu {
        case .workspace: return HeaderMenus.workspace(workspace, recent: recent)
        case .repository:
            return HeaderMenus.repositories(repositories, activeRoot: activeRepository?.root, statuses: statuses)
        }
    }

    /// Makes another repository of the workspace the active one, also for the next time it opens.
    public func setActiveRepository(root: String) async {
        guard root != activeRepository?.root, let repository = repositories.first(where: { $0.root == root }) else {
            return
        }
        activeRepository = repository
        refs = nil
        if let workspace {
            rememberRepository(workspace.id, root)
        }
        async let status: Void = readStatus(of: root)
        async let branches: Void = readRefs()
        _ = await (status, branches)
    }

    /// Looks for the repositories again and reads all of them.
    public func refresh() async {
        guard !folders.isEmpty else {
            return
        }
        let session = self.session
        await findRepositories()
        if session == self.session {
            listingVersion += 1
            treeChanged(repositories.map(\.root))
            await readEverything()
        }
    }

    /// Forgets what is open and drops what is still on its way.
    public func close() {
        openings += 1
        openingCard = nil
        listening?.cancel()
        listening = nil
        let closed = folders
        clear()
        Task {
            await unwatch(closed)
        }
    }

    func clear() {
        // While it still says which workspace that was.
        tabs.willLeave()
        session += 1
        nextScan?.cancel()
        nextScan = nil
        reads = ReadQueue()
        statusHashes = [:]
        statusReadAt = [:]
        folders = []
        workspaceFile = nil
        repositories = []
        statuses = [:]
        activeRepository = nil
        refs = nil
        loadingChanges = nil
        treeVersions = [:]
        problems = []
        told = []
    }

    /// The one that was active in this workspace, else a repository that is a folder of it, else the first one.
    func pickActive() {
        let remembered = workspace.flatMap { rememberedRepository($0.id) }
        activeRepository = repositories.first { $0.root == remembered }
            ?? repositories.first { repo in folders.contains { $0.root == repo.root } }
            ?? repositories.first
        refs = nil
    }
}

extension WorkspaceStore {
    @MainActor
    struct Tabs {
        /// The workspace goes away or gives its place to another one.
        var willLeave: () -> Void = {}
        /// Right after the window heard of it.
        var changed: (FolderChange) -> Void = { _ in }
        /// Asked before the workspace goes: false keeps it.
        var mayLeave: () async -> Bool = { true }
        /// Files may have changed on disk.
        var touched: (TouchedFiles) -> Void = { _ in }
        /// Asked before a folder is taken out: false keeps it, as someone wants to keep edits in its files.
        var mayRemove: (_ folderRoot: String) async -> Bool = { _ in true }
    }

    func foldersChanged(_ change: FolderChange) {
        didChangeFolders(change)
        tabs.changed(change)
    }
}

/// Files that something may have changed, as the watcher tells it.
enum TouchedFiles {
    /// In a repository.
    case repository(root: String)
    /// In a folder of the workspace, outside every repository.
    case folder(root: String)
    /// These, which git ignores.
    case files([String])
}

/// Why the folders of a window are others now.
enum FolderChange {
    /// A workspace opened in place of the last one.
    case opened
    /// A folder came or went, the workspace has another file, or it closed.
    case changed
}
