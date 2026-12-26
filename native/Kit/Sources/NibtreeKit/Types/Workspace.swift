/// A repository in a workspace folder (src-tauri/src/git/repo.rs).
public struct RepoInfo: Codable, Hashable, Sendable {
    public let root: String
    public let name: String
    /// The repository's root inside the workspace folder; empty for that folder itself or a repository around it.
    public let relativePath: String
    /// A submodule of the repository around it.
    public let submodule: Bool
    /// A linked work tree (`git worktree add`).
    public let worktree: Bool
}

/// An opened folder and the repositories in it (src-tauri/src/git/workspace.rs).
public struct WorkspaceInfo: Codable, Hashable, Sendable {
    public let root: String
    public let name: String
    public let repos: [RepoInfo]
}

/// A workspace file as it was read (src-tauri/src/workspace_file.rs).
public struct WorkspaceFile: Codable, Hashable, Sendable {
    /// The file's name without its suffix.
    public let name: String
    /// The folders that are there, as absolute paths.
    public let folders: [String]
    /// The ones that are not, as the file writes them.
    public let missing: [String]
}

/// How a git operation ended that may stop on conflicts (src-tauri/src/commands/mod.rs).
public struct OpOutcome: Codable, Hashable, Sendable {
    public let output: String
    public let conflicts: Bool

    public init(output: String, conflicts: Bool) {
        self.output = output
        self.conflicts = conflicts
    }
}
