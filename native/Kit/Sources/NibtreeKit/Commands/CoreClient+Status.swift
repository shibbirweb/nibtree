extension CoreClient {
    /// A repository's status, or a snapshot without one when it still has `knownHash`.
    public func getStatus(repoPath: String, knownHash: String? = nil) async throws -> StatusSnapshot {
        try await call("get_status", ["repoPath": repoPath, "knownHash": knownHash])
    }
}
