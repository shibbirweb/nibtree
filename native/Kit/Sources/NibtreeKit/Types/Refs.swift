// The branches, tags and remotes of a repository (src-tauri/src/git/refs.rs).

public struct LocalBranch: Codable, Hashable, Sendable {
    public let name: String
    public let isHead: Bool
    public let upstream: String?
    public let ahead: Int
    public let behind: Int
    public let shortId: String?
}

public struct RemoteBranch: Codable, Hashable, Sendable {
    /// With the remote, `origin/feature/x` for example.
    public let name: String
    public let remote: String
    /// Without the remote, `feature/x` for example.
    public let branch: String
}

public struct Refs: Codable, Hashable, Sendable {
    public let local: [LocalBranch]
    public let remote: [RemoteBranch]
    public let tags: [String]
    public let remotes: [String]
}
