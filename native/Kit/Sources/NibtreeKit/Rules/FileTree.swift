/// An entry of the Files panel, by its absolute path.
public struct TreeEntry: Equatable, Sendable {
    public let name: String
    public let path: String
    public let isDir: Bool
    public let ignored: Bool
    public let isRepo: Bool
    /// Gone from the work tree, but git still knows it.
    public let deleted: Bool
    /// A workspace folder as a row of its own, with several of them.
    public let isFolderRoot: Bool

    init(
        name: String, path: String, isDir: Bool = false, ignored: Bool = false, isRepo: Bool = false,
        deleted: Bool = false, isFolderRoot: Bool = false
    ) {
        self.name = name
        self.path = path
        self.isDir = isDir
        self.ignored = ignored
        self.isRepo = isRepo
        self.deleted = deleted
        self.isFolderRoot = isFolderRoot
    }

    public static func == (first: TreeEntry, second: TreeEntry) -> Bool {
        first.isDir == second.isDir && first.ignored == second.ignored && first.isRepo == second.isRepo
            && first.deleted == second.deleted && first.isFolderRoot == second.isFolderRoot
            && WorkspacePaths.isSame(first.name, second.name) && WorkspacePaths.isSame(first.path, second.path)
    }
}

/// An entry with what an open folder shows below it.
public struct FileNode: Sendable {
    public let entry: TreeEntry
    /// Nil for a file, and empty for a closed folder.
    public let children: [FileNode]?

    public var id: String { entry.path }
    public var label: String { entry.name }
}

/// The folders of the Files panel that are read, and which of them are open: `explorerTree.svelte.ts` in
/// `src/lib/views/files` without its calls. Every path is absolute, so several workspace folders never collide.
/// `roots` are the workspace folders. Closing a folder drops what was read below it, so memory does not only grow.
public struct FileTree: Sendable {
    /// What is in a folder that was read, by its path.
    public internal(set) var children: [PathKey: [TreeEntry]] = [:]
    public internal(set) var expanded: Set<PathKey> = []
    /// Folders with more entries than are listed.
    public internal(set) var truncated: Set<PathKey> = []
    /// Workspace folders that could not be read, with the reason.
    public internal(set) var rootErrors: [PathKey: String] = [:]

    public init() {}

    // MARK: What it shows

    /// What is in a folder, with the files that git knows were deleted there.
    func entries(in dirPath: String, deleted: [PathKey]) -> [TreeEntry] {
        guard let onDisk = children[PathKey(dirPath)] else {
            return []
        }
        guard !deleted.isEmpty else {
            return onDisk
        }
        let present = Set(onDisk.map { PathKey($0.path) })
        let gone = deleted.filter { !present.contains($0) }.map { key in
            TreeEntry(name: FilePath.split(key.path).name, path: key.path, deleted: true)
        }
        return gone.isEmpty ? onDisk : Self.sorted(onDisk + gone)
    }

    /// Folders first, then by name as the core sorts them: without case, by UTF-16 units.
    private static func sorted(_ entries: [TreeEntry]) -> [TreeEntry] {
        let keys = entries.map { Array($0.name.lowercased().utf16) }
        let order = entries.indices.sorted { first, second in
            if entries[first].isDir != entries[second].isDir {
                return entries[first].isDir
            }
            if keys[first] != keys[second] {
                return keys[first].lexicographicallyPrecedes(keys[second])
            }
            return first < second
        }
        return order.map { entries[$0] }
    }

    /// The tree's nodes: with one workspace folder what is in it, with several a row for each.
    func nodes(
        folders: [WorkspaceFolder], repoRoots: Set<PathKey>, deletedIn: (String) -> [PathKey]
    ) -> [FileNode] {
        func below(_ dirPath: String) -> [FileNode] {
            entries(in: dirPath, deleted: deletedIn(dirPath)).map { node($0) }
        }
        func node(_ entry: TreeEntry) -> FileNode {
            guard entry.isDir else {
                return FileNode(entry: entry, children: nil)
            }
            return FileNode(entry: entry, children: expanded.contains(PathKey(entry.path)) ? below(entry.path) : [])
        }
        if folders.count == 1 {
            return below(folders[0].root)
        }
        return folders.map { folder in
            node(
                TreeEntry(
                    name: folder.name, path: folder.root, isDir: true,
                    isRepo: repoRoots.contains(PathKey(folder.root)), isFolderRoot: true))
        }
    }

    // MARK: Opening and closing

    /// These are the open folders now. Returns the ones that were closed, which are not read yet.
    mutating func setExpanded(_ dirPaths: [String], roots: [String]) -> [String] {
        let next = Set(dirPaths.map { PathKey($0) })
        let opened = dirPaths.filter { !expanded.contains(PathKey($0)) }
        for key in expanded where !next.contains(key) {
            collapse(key.path, roots: roots)
        }
        open(opened)
        return opened
    }

    mutating func open(_ dirPaths: [String]) {
        expanded.formUnion(dirPaths.map { PathKey($0) })
    }

    /// Also drops what was read below it. A workspace folder keeps its own listing.
    mutating func collapse(_ dirPath: String, roots: [String]) {
        let isRoot = roots.contains { WorkspacePaths.isSame($0, dirPath) }
        expanded = expanded.filter { !WorkspacePaths.isInside(dirPath, $0.path) }
        children = children.filter { key, _ in
            !WorkspacePaths.isInside(dirPath, key.path) || (isRoot && WorkspacePaths.isSame(key.path, dirPath))
        }
    }

    mutating func collapseAll(roots: [String]) {
        let kept = Set(roots.map { PathKey($0) })
        expanded = roots.count > 1 ? [] : kept
        children = children.filter { kept.contains($0.key) }
    }

    // MARK: What to read

    /// The folders that show now: those that were read, and those that still have to be.
    func shownFolders(roots: [String]) -> [String] {
        let shown = roots.count > 1 ? [] : Set(roots.map { PathKey($0) })
        // A closed workspace folder keeps its listing, so that one is kept right too.
        let read = Set(roots.map { PathKey($0) }).filter { children[$0] != nil }
        return shown.union(read).union(expanded).map(\.path).sorted { $0.utf8.lexicographicallyPrecedes($1.utf8) }
    }

    /// The ones of them that were not read yet.
    func unreadFolders(roots: [String]) -> [String] {
        shownFolders(roots: roots).filter { children[PathKey($0)] == nil }
    }

    // MARK: Forgetting

    /// Only what lies in these workspace folders stays.
    mutating func keep(roots: [String]) {
        let isKept = { (key: PathKey) in roots.contains { WorkspacePaths.isInside($0, key.path) } }
        expanded = expanded.filter(isKept)
        children = children.filter { isKept($0.key) }
        truncated = truncated.filter(isKept)
        rootErrors = rootErrors.filter { isKept($0.key) }
    }

    /// Entries that went away, with all below them.
    mutating func forget(_ paths: [String]) {
        let isGone = { (key: PathKey) in paths.contains { WorkspacePaths.isInside($0, key.path) } }
        expanded = expanded.filter { !isGone($0) }
        children = children.filter { !isGone($0.key) }
    }

    /// What was read; the open folders stay open.
    mutating func forgetListings() {
        children = [:]
        truncated = []
        rootErrors = [:]
    }

    /// Entries that were renamed or moved: open folders follow, and are returned to be read at their new place.
    mutating func apply(_ moves: [WorkspacePaths.Move]) -> [String] {
        let isMoved = { (key: PathKey) in moves.contains { WorkspacePaths.isInside($0.from, key.path) } }
        let reopened = expanded.filter(isMoved).map { WorkspacePaths.moved($0.path, by: moves) }
        expanded = expanded.filter { !isMoved($0) }
        open(reopened)
        children = children.filter { !isMoved($0.key) }
        return reopened
    }
}
