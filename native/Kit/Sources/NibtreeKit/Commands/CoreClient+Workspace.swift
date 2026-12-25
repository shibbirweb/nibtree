extension CoreClient {
    /// Opens a folder and finds the repositories in it.
    public func openWorkspace(folderPath: String) async throws -> WorkspaceInfo {
        try await call("open_workspace", ["folderPath": folderPath])
    }

    /// Looks for the repositories of a workspace folder again.
    public func discoverRepositories(workspaceRoot: String) async throws -> [RepoInfo] {
        try await call("discover_repositories", ["workspaceRoot": workspaceRoot])
    }

    /// Watches a workspace folder for a window, instead of what the window watched there before. Changes come as the
    /// events `RepoChangedEvent` and `WorkspaceChangedEvent`, until the window is released.
    public func watchWorkspace(workspaceRoot: String, repoRoots: [String], window: String) async throws {
        try await call("watch_workspace", ["workspaceRoot": workspaceRoot, "repoRoots": repoRoots], window: window)
    }

    /// Stops watching a folder for a window.
    public func unwatchWorkspace(workspaceRoot: String, window: String) async throws {
        try await call("unwatch_workspace", ["workspaceRoot": workspaceRoot], window: window)
    }

    /// `git init` in a folder.
    public func initRepository(folderPath: String) async throws -> RepoInfo {
        try await call("init_repository", ["folderPath": folderPath])
    }

    /// Reads a workspace file, ours or VS Code's.
    public func readWorkspaceFile(filePath: String) async throws -> WorkspaceFile {
        try await call("read_workspace_file", ["filePath": filePath])
    }

    /// Writes the folders into a workspace file and keeps what else is in it.
    public func writeWorkspaceFile(filePath: String, folders: [String]) async throws {
        try await call("write_workspace_file", ["filePath": filePath, "folders": folders])
    }
}
