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

    /// The core looks at no more paths than this in one call: it says no to the others.
    static let mostExistChecks = 64

    /// Whether each of these absolute paths is a file inside the workspace, in their order.
    public func filesExist(workspaceRoots: [String], filePaths: [String]) async throws -> [Bool] {
        try await call("files_exist", ["workspaceRoots": workspaceRoots, "filePaths": filePaths])
    }
}
