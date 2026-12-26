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

    // MARK: A file's text

    /// Reads a file for an editor. With the version it knows, an unchanged file costs no read.
    public func readWorktreeFile(
        repoPath: String, filePath: String, knownVersion: String? = nil
    ) async throws -> FileContent {
        try await call(
            "read_worktree_file", ["repoPath": repoPath, "filePath": filePath, "knownVersion": knownVersion])
    }

    /// Writes an editor's text over a file, with the line ends it had, and gives its new version.
    public func writeWorktreeFile(
        repoPath: String, filePath: String, content: String, eol: LineEnd
    ) async throws -> String {
        try await call(
            "write_worktree_file", ["repoPath": repoPath, "filePath": filePath, "content": content, "eol": eol])
    }

    /// The files in the window's tabs: the watcher then tells of them also where git ignores them.
    public func watchOpenFiles(_ filePaths: [String], window: String) async throws {
        try await call("watch_open_files", ["filePaths": filePaths], window: window)
    }

    // MARK: Texts that were not saved

    /// Keeps a tab's text for the next start, in place of the one kept before. `base` is the mark of the text on disk
    /// that it was edited from.
    public func unsavedWrite(
        tabPath: String, workspaceId: String, base: String? = nil, text: String
    ) async throws {
        try await callRaw(
            "unsaved_write", ["tabPath": tabPath, "workspaceId": workspaceId, "base": base], text: text)
    }

    /// Nil when none is kept.
    public func unsavedRead(tabPath: String) async throws -> UnsavedText? {
        try await call("unsaved_read", ["tabPath": tabPath])
    }

    public func unsavedRemove(tabPaths: [String]) async throws {
        try await call("unsaved_remove", ["tabPaths": tabPaths])
    }

    /// What is kept, without the texts, the oldest first.
    public func unsavedList() async throws -> [UnsavedMeta] {
        try await call("unsaved_list")
    }
}
