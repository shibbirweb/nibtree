import Observation

/// What a window's Files panel shows: the folders that were read and are open, the rows selected, and the file in the
/// editor (`explorerTree.svelte.ts` and `watchExplorer.svelte.ts` in `src/lib/views/files`). It reads only while a
/// panel shows it. Hidden, it forgets what it read but not which folders are open: showing them again takes one call
/// for each workspace folder, as without them.
@MainActor
@Observable
public final class FilesStore {
    public private(set) var tree = FileTree()
    public internal(set) var selection = TreeSelection.none
    /// The file in the editor.
    public private(set) var openedFile: String?

    /// Opens a file in the editor, with `pin` in a tab that stays.
    @ObservationIgnored public var openFile: (_ path: String, _ pin: Bool) -> Void = { _, _ in }

    @ObservationIgnored let workspace: WorkspaceStore
    /// Many events come at once: the folders are read again when they stop.
    @ObservationIgnored let refreshDelay: Duration

    /// More than one for a moment while the panel moves to the other side.
    @ObservationIgnored private var viewers = 0
    /// Another one with each time the panel shows: what follows for an earlier one ends.
    @ObservationIgnored private var round = 0
    @ObservationIgnored private var seen: Seen?
    @ObservationIgnored private var knownRoots: Set<PathKey> = []
    @ObservationIgnored private var nextRefresh: Task<Void, Never>?

    /// The state of each folder when it was read, by which the core knows an unchanged one.
    @ObservationIgnored private var stamps: [PathKey: String] = [:]
    /// The latest request for each folder on its way: an older answer never replaces a newer one.
    @ObservationIgnored private var requests: [PathKey: Int] = [:]
    @ObservationIgnored private var requestCount = 0

    @ObservationIgnored private var treeVersion = 0
    @ObservationIgnored private var built: (key: NodesKey, nodes: [FileNode])?
    /// How often the nodes were made, for the tests.
    @ObservationIgnored private(set) var buildCount = 0
    @ObservationIgnored private var tones: [String: (hash: String, tones: RepoTones)] = [:]

    public convenience init(workspace: WorkspaceStore) {
        self.init(workspace: workspace, refreshDelay: .milliseconds(250))
    }

    init(workspace: WorkspaceStore, refreshDelay: Duration) {
        self.workspace = workspace
        self.refreshDelay = refreshDelay
    }

    var roots: [String] { workspace.folders.map(\.root) }

    @discardableResult
    func change<Result>(_ edit: (inout FileTree) -> Result) -> Result {
        treeVersion += 1
        return edit(&tree)
    }

    // MARK: What it shows

    /// What git says about the files of every repository. A status that did not change is not worked out again.
    public var changes: WorkspaceTones {
        var known: [String: (hash: String, tones: RepoTones)] = [:]
        for repo in workspace.repositories {
            guard let status = workspace.statuses[repo.root] else {
                continue
            }
            let hash = workspace.statusHashes[repo.root] ?? ""
            if let last = tones[repo.root], last.hash == hash {
                known[repo.root] = last
            } else {
                known[repo.root] = (hash, RepoTones(status.files, repoRoot: repo.root))
            }
        }
        tones = known
        return WorkspaceTones(repos: workspace.repositories.compactMap { known[$0.root]?.tones })
    }

    /// The tree's nodes, made again only when folders were read, opened or closed, or files deleted: not for a
    /// selection or a status that only changes colors.
    public var nodes: [FileNode] {
        let changes = self.changes
        let (tree, folders) = (self.tree, workspace.folders)
        let key = NodesKey(
            treeVersion: treeVersion, folders: folders, repoRoots: workspace.repositories.map(\.root),
            deleted: changes.repos.map(\.deleted))
        if let built, built.key == key {
            return built.nodes
        }
        let nodes = tree.nodes(folders: folders, repoRoots: Set(key.repoRoots.map { PathKey($0) })) {
            changes.deleted(in: $0)
        }
        built = (key, nodes)
        buildCount += 1
        return nodes
    }

    private struct NodesKey: Equatable {
        let treeVersion: Int
        let folders: [WorkspaceFolder]
        let repoRoots: [String]
        let deleted: [[PathKey: [PathKey]]]
    }

    /// The entries of the rows, top down.
    var shownEntries: [TreeEntry] {
        var entries: [TreeEntry] = []
        func visit(_ nodes: [FileNode]) {
            for node in nodes {
                entries.append(node.entry)
                visit(node.children ?? [])
            }
        }
        visit(nodes)
        return entries
    }

    // MARK: Following the workspace

    private struct Seen: Equatable {
        let roots: [PathKey]
        let repoRoots: [String]
        let listing: Int
    }

    /// A panel shows it from now on.
    public func show() {
        viewers += 1
        guard viewers == 1 else {
            return
        }
        round += 1
        seen = nil
        follow(round)
    }

    public func hide() {
        viewers = max(0, viewers - 1)
        guard viewers == 0 else {
            return
        }
        round += 1
        nextRefresh?.cancel()
        nextRefresh = nil
        requests = [:]
        stamps = [:]
        change { $0.forgetListings() }
    }

    var isShown: Bool { viewers > 0 }

    private func follow(_ round: Int) {
        guard round == self.round, isShown else {
            return
        }
        let now = withObservationTracking {
            Seen(
                roots: workspace.folders.map { PathKey($0.root) }, repoRoots: workspace.repositories.map(\.root),
                listing: workspace.listingVersion)
        } onChange: { [weak self] in
            Task { @MainActor [weak self] in
                self?.follow(round)
            }
        }
        let before = seen
        seen = now
        if before?.roots != now.roots {
            foldersChanged()
        }
        if let before, before.repoRoots != now.repoRoots || before.listing != now.listing {
            refreshSoon()
        }
    }

    /// New folders open, and what lay in those that went is forgotten.
    private func foldersChanged() {
        let roots = self.roots
        let added = roots.filter { !knownRoots.contains(PathKey($0)) }
        knownRoots = Set(roots.map { PathKey($0) })
        change { tree in
            tree.keep(roots: roots)
            tree.open(added)
        }
        let isKept = { (key: PathKey) in roots.contains { WorkspacePaths.isInside($0, key.path) } }
        selection = TreeSelection(
            paths: selection.paths.filter(isKept), anchor: selection.anchor.flatMap { isKept($0) ? $0 : nil },
            focus: selection.focus.flatMap { isKept($0) ? $0 : nil })
        if let path = openedFile, !isKept(PathKey(path)) {
            openedFile = nil
        }
        let unread = tree.unreadFolders(roots: roots)
        Task {
            await load(unread)
        }
    }

    private func refreshSoon() {
        nextRefresh?.cancel()
        nextRefresh = Task { [weak self, refreshDelay] in
            try? await Task.sleep(for: refreshDelay)
            guard !Task.isCancelled, let self else {
                return
            }
            // From here on it goes to its end: only the wait begins again with the next change.
            nextRefresh = nil
            await refresh()
        }
    }

    // MARK: Reading

    /// Reads the folders again that show now. The core reads only those that changed.
    public func refresh() async {
        await load(tree.shownFolders(roots: roots))
    }

    /// Lists folders with one call for each workspace folder, and takes all answers in one step.
    func load(_ dirPaths: [String]) async {
        let folders = workspace.folders
        let groups = FolderListings.groups(dirPaths) { WorkspacePaths.folder(for: $0, in: folders)?.root }
        guard isShown, !groups.isEmpty else {
            return
        }
        var sent: [PathKey: Int] = [:]
        for dirPath in groups.flatMap(\.dirPaths) {
            requestCount += 1
            requests[PathKey(dirPath)] = requestCount
            sent[PathKey(dirPath)] = requestCount
        }
        let (client, repoRoots) = (workspace.client, workspace.repositories.map(\.root))
        let answers = await withTaskGroup(of: FolderAnswer.self) { calls in
            for group in groups {
                let known = FolderListings.known(in: group, stamps: stamps, children: tree.children)
                calls.addTask {
                    await FilesStore.list(group, repoRoots: repoRoots, known: known, client: client)
                }
            }
            var answers: [FolderAnswer] = []
            for await answer in calls {
                answers.append(answer)
            }
            return answers
        }
        take(answers, sent: sent)
    }

    private nonisolated static func list(
        _ group: FolderListings.Group, repoRoots: [String], known: [String: String], client: CoreClient
    ) async -> FolderAnswer {
        var answer = FolderAnswer(root: group.root, dirPaths: group.dirPaths)
        do {
            answer.listings = try await client.listDirectories(
                rootPath: group.root, dirPaths: group.dirPaths.map { WorkspacePaths.relative(to: group.root, $0) },
                repoRoots: repoRoots, known: known)
        } catch {
            answer.error = (error as? CoreError)?.message ?? "\(error)"
        }
        return answer
    }

    private func take(_ answers: [FolderAnswer], sent: [PathKey: Int]) {
        let roots = Set(self.roots.map { PathKey($0) })
        var current: Set<PathKey> = []
        for (key, request) in sent where requests[key] == request {
            requests[key] = nil
            // Closed meanwhile, or its workspace folder is: nobody would drop it later.
            if roots.contains(key) || tree.expanded.contains(key) {
                current.insert(key)
            }
        }
        var next = tree
        if next.apply(answers, stamps: &stamps, isCurrent: { current.contains(PathKey($0)) }) {
            change { $0 = next }
        }
    }

    /// The file in the editor is another one now. It is selected, unless it is part of what is selected.
    public func follow(openedFile path: String?) {
        openedFile = path
        if let path, !selection.paths.contains(PathKey(path)) {
            selection = .only(PathKey(path))
        }
    }

    /// A folder was asked for and did not answer yet.
    var isReading: Bool { !requests.isEmpty }

    /// What it still waits for, in words, or nil.
    public var unfinished: String? {
        if let key = requests.keys.first {
            return "reading \(requests.count) folders of the Files panel, one is \(key.path)"
        }
        return nextRefresh == nil ? nil : "waiting until the folders of the Files panel stop changing"
    }
}
