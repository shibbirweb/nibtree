/// How far the index of a workspace's files is (`src-tauri/src/file_search.rs`).
public struct FileSearchProgress: Codable, Hashable, Sendable {
    public let indexed: Int
    public let done: Bool
    /// There are more files than the index takes.
    public let truncated: Bool

    public init(indexed: Int, done: Bool, truncated: Bool) {
        self.indexed = indexed
        self.done = done
        self.truncated = truncated
    }
}

/// A file that the search found.
public struct FileSearchItem: Codable, Hashable, Sendable {
    /// Absolute.
    public let path: String
    /// The workspace folder it is in.
    public let root: String
    public let relativePath: String
    /// The code points of `relativePath` that match, in their order.
    public let indices: [Int]
    public let score: Int
}

/// The best files for a query, among those that are indexed so far.
public struct FileSearchResults: Codable, Hashable, Sendable {
    public let items: [FileSearchItem]
    /// Every file that matched.
    public let matched: Int
    public let indexed: Int
    public let done: Bool
    public let truncated: Bool
    /// From "name:42:7", counted from 1.
    public let line: Int?
    public let column: Int?
}
