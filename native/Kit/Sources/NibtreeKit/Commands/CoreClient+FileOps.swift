/// Writes of the Files panel. Paths are absolute, and the core refuses any outside of `workspaceRoots`.
extension CoreClient {
    /// Creates a file or folder and gives its path. `name` may be "a/b.ts", whose folders are created too.
    public func fileCreate(
        workspaceRoots: [String], parentDir: String, name: String, isDir: Bool
    ) async throws -> String {
        try await call(
            "file_create", ["workspaceRoots": workspaceRoots, "parentDir": parentDir, "name": name, "isDir": isDir])
    }

    /// Renames an entry and gives its new path.
    public func fileRename(workspaceRoots: [String], entryPath: String, newName: String) async throws -> String {
        try await call(
            "file_rename", ["workspaceRoots": workspaceRoots, "entryPath": entryPath, "newName": newName])
    }

    /// Copies into a folder and gives the new paths. A name that is taken becomes "cart copy.ts".
    public func fileCopy(
        workspaceRoots: [String], sourcePaths: [String], targetDir: String
    ) async throws -> [String] {
        try await call(
            "file_copy", ["workspaceRoots": workspaceRoots, "sourcePaths": sourcePaths, "targetDir": targetDir])
    }

    /// The same for files that were dropped from Finder: only these may lie outside of the workspace.
    public func fileCopyIn(
        workspaceRoots: [String], sourcePaths: [String], targetDir: String
    ) async throws -> [String] {
        try await call(
            "file_copy_in", ["workspaceRoots": workspaceRoots, "sourcePaths": sourcePaths, "targetDir": targetDir])
    }

    /// Moves into a folder and gives what moved. A name that is taken is an error, before anything moves.
    public func fileMove(
        workspaceRoots: [String], sourcePaths: [String], targetDir: String
    ) async throws -> [WorkspacePaths.Move] {
        try await call(
            "file_move",
            [
                "workspaceRoots": workspaceRoots, "sourcePaths": sourcePaths, "targetDir": targetDir, "dryRun": false,
            ])
    }

    /// Tries a move without moving anything: the first name that the folder has already, nil when it can go ahead.
    /// Everything else that the move would refuse is the same error.
    public func fileMoveClash(
        workspaceRoots: [String], sourcePaths: [String], targetDir: String
    ) async throws -> String? {
        // Null is an answer here.
        let answer: JSONValue = try await call(
            "file_move",
            ["workspaceRoots": workspaceRoots, "sourcePaths": sourcePaths, "targetDir": targetDir, "dryRun": true])
        return answer.text
    }

    /// Moves entries to the Trash.
    public func fileTrash(workspaceRoots: [String], entryPaths: [String]) async throws {
        try await call("file_trash", ["workspaceRoots": workspaceRoots, "entryPaths": entryPaths])
    }
}
