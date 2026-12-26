/// Finds the entry that is a path or holds it. Thousands of paths may move at once, so it does not go through all the
/// entries for each path.
struct PathIndex<Value: Sendable>: Sendable {
    private let values: [PathKey: Value]

    /// Of two entries with one path the first counts.
    init(_ entries: [(path: String, value: Value)]) {
        values = Dictionary(entries.map { (PathKey($0.path), $0.value) }, uniquingKeysWith: { first, _ in first })
    }

    /// The outermost entry that is `path` or a folder around it.
    func holder(of path: String) -> (path: String, value: Value)? {
        for slash in path.utf8.indices where path.utf8[slash] == UInt8(ascii: "/") {
            let folder = String(path[..<slash])
            if let value = values[PathKey(folder)] {
                return (folder, value)
            }
        }
        return values[PathKey(path)].map { (path, $0) }
    }
}

extension PathIndex where Value == Bool {
    init(of paths: [String]) {
        self.init(paths.map { (path: $0, value: true) })
    }

    func holds(_ path: String) -> Bool { holder(of: path) != nil }
}

extension PathIndex where Value == String {
    /// Where entries went.
    init(_ moves: [WorkspacePaths.Move]) {
        self.init(moves.map { (path: $0.from, value: $0.to) })
    }

    /// Where a path is now, or nil when it did not move.
    func moved(_ path: String) -> String? {
        holder(of: path).map { WorkspacePaths.join($0.value, WorkspacePaths.relative(to: $0.path, path)) }
    }
}
