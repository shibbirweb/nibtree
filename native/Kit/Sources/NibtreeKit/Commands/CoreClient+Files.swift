extension CoreClient {
    /// Lists folders of a workspace folder in one call, in the order asked. `dirPaths` are inside `rootPath`, and
    /// `known` has the stamps of the ones the caller still holds: an unchanged folder is not read again.
    public func listDirectories(
        rootPath: String, dirPaths: [String], repoRoots: [String], known: [String: String] = [:]
    ) async throws -> [FolderListing] {
        try await call(
            "list_directories",
            ["rootPath": rootPath, "dirPaths": dirPaths, "repoRoots": repoRoots, "known": known])
    }
}
