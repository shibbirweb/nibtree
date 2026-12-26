/// Where an absolute path belongs: its workspace folder, its repository and the path inside that one. The rules of
/// `src/lib/stores/workspacePaths.ts`, without its Windows half. Tabs, the tree and history hold absolute paths, git
/// commands take paths inside a repository, and only this turns one into the other. Paths are compared byte by byte:
/// a `String` takes two spellings of an accent for the same, and "/" with an accent after it for another character.
public enum WorkspacePaths {
    /// A file as git commands take it.
    public struct Location: Hashable, Sendable {
        public let repository: RepoInfo
        /// Inside the repository; empty for the repository itself.
        public let path: String
    }

    /// An entry that was renamed or moved.
    public struct Move: Codable, Hashable, Sendable {
        public let from: String
        public let to: String

        public init(from: String, to: String) {
            self.from = from
            self.to = to
        }
    }

    public static func isSame(_ first: String, _ second: String) -> Bool {
        first.utf8.elementsEqual(second.utf8)
    }

    /// Whether an absolute path is `root` or something below it.
    public static func isInside(_ root: String, _ absolutePath: String) -> Bool {
        isSame(absolutePath, root) || absolutePath.utf8.starts(with: withSlash(root).utf8)
    }

    /// A path below `root` without it; empty for `root` itself. Ask `isInside` first.
    public static func relative(to root: String, _ absolutePath: String) -> String {
        if isSame(absolutePath, root) {
            return ""
        }
        return String(decoding: absolutePath.utf8.dropFirst(withSlash(root).utf8.count), as: UTF8.self)
    }

    public static func join(_ root: String, _ relativePath: String) -> String {
        relativePath.isEmpty ? root : withSlash(root) + relativePath
    }

    private static func withSlash(_ root: String) -> String {
        root.utf8.last == UInt8(ascii: "/") ? root : "\(root)/"
    }

    /// The deepest repository that holds an absolute path.
    public static func repository(for absolutePath: String, in repositories: [RepoInfo]) -> RepoInfo? {
        deepest(repositories, holding: absolutePath, root: \.root)
    }

    /// The workspace folder that holds an absolute path, the deepest one when folders nest.
    public static func folder(for absolutePath: String, in folders: [WorkspaceFolder]) -> WorkspaceFolder? {
        deepest(folders, holding: absolutePath, root: \.root)
    }

    private static func deepest<Place>(
        _ places: [Place], holding absolutePath: String, root: (Place) -> String
    ) -> Place? {
        var best: Place?
        for place in places where isInside(root(place), absolutePath) {
            if let found = best, root(place).utf8.count <= root(found).utf8.count {
                continue
            }
            best = place
        }
        return best
    }

    /// Which repository an absolute path belongs to, and its path inside it.
    public static func locate(_ absolutePath: String, in repositories: [RepoInfo]) -> Location? {
        repository(for: absolutePath, in: repositories).map { repository in
            Location(repository: repository, path: relative(to: repository.root, absolutePath))
        }
    }

    /// The same for a path inside a workspace folder.
    public static func locate(_ path: String, inFolder folderRoot: String, _ repositories: [RepoInfo]) -> Location? {
        locate(join(folderRoot, path), in: repositories)
    }

    /// A repository's path as one inside a workspace folder; nil when it lies outside of it.
    public static func inFolder(_ folderRoot: String, repoRoot: String, path: String) -> String? {
        let absolutePath = join(repoRoot, path)
        return isInside(folderRoot, absolutePath) ? relative(to: folderRoot, absolutePath) : nil
    }

    /// Where a path is after renames or moves: the moved entry itself, or anything inside a moved folder.
    public static func moved(_ absolutePath: String, by moves: [Move]) -> String {
        guard let move = moves.first(where: { isInside($0.from, absolutePath) }) else {
            return absolutePath
        }
        return join(move.to, relative(to: move.from, absolutePath))
    }

    /// The paths that are one of `entries` or lie inside one.
    public static func paths(_ paths: [String], under entries: [String]) -> [String] {
        paths.filter { path in entries.contains { isInside($0, path) } }
    }
}
