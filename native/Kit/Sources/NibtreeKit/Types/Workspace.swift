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
