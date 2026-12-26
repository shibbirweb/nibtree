/// A path to look something up by, compared byte by byte. A `String` takes two spellings of an accent for the same one,
/// also as a key, but a disk may hold a file of each.
public struct PathKey: Hashable, Sendable {
    public let path: String

    public init(_ path: String) {
        self.path = path
    }

    public static func == (first: PathKey, second: PathKey) -> Bool {
        // Paths that differ for a `String` differ in their bytes too, and it finds that out faster.
        first.path == second.path && WorkspacePaths.isSame(first.path, second.path)
    }

    public func hash(into hasher: inout Hasher) {
        var path = path
        path.withUTF8 { hasher.combine(bytes: UnsafeRawBufferPointer($0)) }
    }
}
