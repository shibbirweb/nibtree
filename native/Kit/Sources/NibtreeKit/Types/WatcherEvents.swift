// What a watched workspace folder reports (src-tauri/src/watcher.rs).

/// The event `repo-changed`.
public struct RepoChangedEvent: Codable, Hashable, Sendable {
    public static let name = "repo-changed"

    public let repoPath: String
    /// HEAD, a branch, tag, remote branch or the stash moved, or a linked work tree changed.
    public let refs: Bool
    /// The repository's config changed (remotes, upstreams).
    public let config: Bool
    /// The index changed, or something else in `.git` that the status reads.
    public let index: Bool
    /// A merge, rebase, cherry-pick, revert or bisect started, moved on or ended.
    public let opState: Bool
    /// A file that git does not ignore changed.
    public let workTree: Bool
    /// Files were created, deleted or renamed, or the ignore rules changed.
    public let structure: Bool
    /// A `.gitattributes` file changed.
    public let attributes: Bool
}

/// The event `workspace-changed`.
public struct WorkspaceChangedEvent: Codable, Hashable, Sendable {
    public static let name = "workspace-changed"

    public let workspaceRoot: String
    /// A repository may have appeared or gone, so the folder should be read again.
    public let reposChanged: Bool
    /// Files were created, deleted or renamed, or the ignore rules changed: listings are out of date.
    public let structure: Bool
    /// Files outside every repository changed; no status follows them.
    public let outsideRepos: Bool
}

/// The event `open-files-changed`.
public struct OpenFilesChangedEvent: Codable, Hashable, Sendable {
    public static let name = "open-files-changed"

    /// Files in the window's tabs that changed where git ignores them, so no status tells of it.
    public let filePaths: [String]
}
