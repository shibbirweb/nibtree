// Ignore files (src-tauri/src/commands/ignore.rs).

public enum IgnoreTarget: String, Codable, Sendable {
    /// The `.gitignore` at the top of the repository, which is committed.
    case gitignore
    /// `.git/info/exclude`: only this copy of the repository.
    case exclude

    public var fileName: String { self == .gitignore ? ".gitignore" : ".git/info/exclude" }
}

public struct IgnoreOutcome: Codable, Hashable, Sendable {
    /// Its absolute path.
    public let ignoreFile: String
    public let added: [String]
    /// The patterns that it had already.
    public let existing: [String]
    /// Files in git that the patterns match, by their paths in the repository.
    public let trackedPaths: [String]
}
