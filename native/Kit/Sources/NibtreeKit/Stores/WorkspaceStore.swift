import Observation

public struct WorkspaceFolder: Identifiable, Hashable, Sendable {
    public let root: String
    public let name: String

    public var id: String { root }
}

/// How many statuses of a folder that just opened are read.
public struct LoadingChanges: Hashable, Sendable {
    public let done: Int
    public let total: Int
}

/// What a window has open: its folder, the repositories in it with their statuses, and the active repository. It
/// follows changes on disk until it is closed. The part of `src/lib/stores/repo.svelte.ts` that reads.
@MainActor
@Observable
public final class WorkspaceStore {
    /// At most this many statuses are read at once: each one reads a whole work tree.
    static let mostReadsAtOnce = 4

    public internal(set) var folders: [WorkspaceFolder] = []
    /// Every repository of the folders, parents before children.
    public internal(set) var repositories: [RepoInfo] = []
    /// The latest status by repository root; none while the first one is read.
    public internal(set) var statuses: [String: RepoStatus] = [:]
    /// Nil when no folder holds a repository.
    public internal(set) var activeRepository: RepoInfo?
    /// Branches, tags and remotes of the active repository; nil while they are read.
    public internal(set) var refs: Refs?
    /// The path of a folder on its way: there is nothing else to show of it yet.
    public internal(set) var openingFolder: String?
    /// Nil once every status of a folder that opened is there.
    public internal(set) var loadingChanges: LoadingChanges?
    public internal(set) var problems: [WorkspaceProblem] = []

    /// Called when a folder opened, before its statuses are read.
    @ObservationIgnored var didShowFolders: () -> Void = {}

    let client: CoreClient
    let windowLabel: String
    /// A clone or an init makes many events: the repositories are looked for once they stop.
    let scanDelay: Duration

    /// Changes with every folder that opens or closes. What was asked for before that is dropped when it answers.
    @ObservationIgnored var session = 0
    @ObservationIgnored var openings = 0
    @ObservationIgnored var scans = 0
    @ObservationIgnored var reads = ReadQueue()
    @ObservationIgnored let slots = ReadSlots(WorkspaceStore.mostReadsAtOnce)
    /// The hash of each status held, so that an unchanged one is not sent again.
    @ObservationIgnored var statusHashes: [String: String] = [:]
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

    /// The status of the active repository.
    public var activeStatus: RepoStatus? {
        activeRepository.flatMap { statuses[$0.root] }
    }

    /// Changed files across every repository.
    public var changeCount: Int {
        statuses.values.reduce(0) { $0 + $1.files.count }
    }

    /// Opens a folder in place of the one that is open, and returns when every status is read. When the folder is
    /// gone or cannot be read, what was open stays, and `problem` says why. True when it opened.
    @discardableResult
    public func open(folderPath: String) async -> Bool {
        openings += 1
        let opening = openings
        openingFolder = folderPath
        do {
            let workspace = try await client.openWorkspace(folderPath: folderPath)
            // Another folder was asked for meanwhile, or the window closed.
            guard opening == openings else {
                return false
            }
            openingFolder = nil
            await show(workspace)
            return true
        } catch {
            guard opening == openings else {
                return false
            }
            openingFolder = nil
            if error is CancellationError {
                return false
            }
            let failure = OpeningProgress.failure(folderPaths: [folderPath], message: Self.message(error))
            report(WorkspaceProblem(source: .opening, title: failure.title, detail: failure.detail))
            return false
        }
    }

    /// Makes another repository of the folder the active one.
    public func setActiveRepository(root: String) async {
        guard root != activeRepository?.root, let repository = repositories.first(where: { $0.root == root }) else {
            return
        }
        activeRepository = repository
        refs = nil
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
            await readEverything()
        }
    }

    /// Closes the folder.
    public func close() {
        openings += 1
        openingFolder = nil
        listening?.cancel()
        listening = nil
        let closed = folders
        clear()
        Task {
            await unwatch(closed)
        }
    }

    private func show(_ workspace: WorkspaceInfo) async {
        let previous = folders
        clear()
        let session = self.session
        folders = [WorkspaceFolder(root: workspace.root, name: workspace.name)]
        repositories = workspace.repos
        pickActive()
        didShowFolders()
        // Before the first read, so that no change after it is missed.
        listen()
        await watch()
        await unwatch(previous)
        if session == self.session {
            await readEverything(counting: true)
        }
    }

    private func clear() {
        session += 1
        nextScan?.cancel()
        nextScan = nil
        reads = ReadQueue()
        statusHashes = [:]
        folders = []
        repositories = []
        statuses = [:]
        activeRepository = nil
        refs = nil
        loadingChanges = nil
        problems = []
    }

    /// The repository that is the folder itself, else the first one.
    func pickActive() {
        activeRepository = repositories.first { repo in folders.contains { $0.root == repo.root } }
            ?? repositories.first
        refs = nil
    }
}
