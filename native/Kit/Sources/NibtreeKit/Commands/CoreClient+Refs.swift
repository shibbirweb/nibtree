extension CoreClient {
    /// A repository's branches, tags and remotes.
    public func getRefs(repoPath: String) async throws -> Refs {
        try await call("get_refs", ["repoPath": repoPath])
    }
}
