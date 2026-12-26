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

/// How the lines of a file end. A file with both kinds is written with the one it has more of.
public enum LineEnd: CoreWord {
    case lf, crlf
    case unknown(String)

    public static let known: [LineEnd] = [.lf, .crlf]

    public var word: String {
        switch self {
        case .lf: "lf"
        case .crlf: "crlf"
        case .unknown(let word): word
        }
    }
}

/// A file as the editor reads it.
public struct FileContent: Codable, Hashable, Sendable {
    /// As it was asked for.
    public let path: String
    /// With "\n" at the end of its lines; empty for a file that is not shown.
    public let content: String
    public let eol: LineEnd
    /// Not UTF-8, or with a zero byte near its start.
    public let binary: Bool
    /// Over 4 MB.
    public let tooLarge: Bool
    public let size: Int
    /// The state of the file on disk, to ask with the next time.
    public let version: String
    /// It still has the version that was asked with: nothing else is filled in.
    public let unchanged: Bool
}

/// A text that was not saved, kept for the next start (src-tauri/src/unsaved.rs).
public struct UnsavedMeta: Codable, Hashable, Sendable {
    /// Of a file, or "untitled:" and an id.
    public let tabPath: String
    public let workspaceId: String
    /// Milliseconds since 1970.
    public let savedAt: Int
    /// The mark of the text on disk that it was edited from (`EditorLines.mark`).
    public let base: String?
}

public struct UnsavedText: Codable, Hashable, Sendable {
    public let tabPath: String
    public let workspaceId: String
    public let savedAt: Int
    public let base: String?
    public let text: String
}
