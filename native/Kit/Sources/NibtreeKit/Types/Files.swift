// A folder as the Files panel lists it (src-tauri/src/git/files.rs).

public struct DirEntry: Codable, Hashable, Sendable {
    /// Its path is the listed folder joined with it.
    public let name: String
    /// A link to a folder is one too.
    public let isDir: Bool
    /// By the ignore rules of the deepest repository that holds it.
    public let ignored: Bool
    /// The root of one of the workspace's repositories.
    public let isRepo: Bool
}

public struct FolderListing: Codable, Hashable, Sendable {
    /// As it was asked for, inside the workspace folder; empty for that folder itself.
    public let dirPath: String
    /// The folder's state, to send as the known one the next time.
    public let stamp: String
    /// It still has the known stamp: it was not read, and `entries` is empty.
    public let unchanged: Bool
    /// Folders first, both by name.
    public let entries: [DirEntry]
    /// Only the first 5000 entries are here.
    public let truncated: Bool
    /// Why it could not be read.
    public let error: String?
}
