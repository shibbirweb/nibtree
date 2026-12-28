/// Paths are inside the repository.
extension CoreClient {
    /// A repository's status, or a snapshot without one when it still has `knownHash`.
    public func getStatus(repoPath: String, knownHash: String? = nil) async throws -> StatusSnapshot {
        try await call("get_status", ["repoPath": repoPath, "knownHash": knownHash])
    }

    public func stageFiles(repoPath: String, filePaths: [String]) async throws {
        try await call("stage_files", ["repoPath": repoPath, "filePaths": filePaths])
    }

    public func unstageFiles(repoPath: String, filePaths: [String]) async throws {
        try await call("unstage_files", ["repoPath": repoPath, "filePaths": filePaths])
    }

    /// Gives tracked files their staged version back and deletes untracked ones.
    public func discardFiles(repoPath: String, trackedPaths: [String], untrackedPaths: [String]) async throws {
        try await call(
            "discard_files",
            ["repoPath": repoPath, "trackedPaths": trackedPaths, "untrackedPaths": untrackedPaths])
    }

    /// Adds lines to an ignore file. `filePaths` are what the patterns were made for, to find tracked files.
    public func addToIgnore(
        repoPath: String, patterns: [String], target: IgnoreTarget, filePaths: [String]
    ) async throws -> IgnoreOutcome {
        try await call(
            "add_to_ignore",
            ["repoPath": repoPath, "patterns": patterns, "target": target.rawValue, "filePaths": filePaths])
    }

    /// The ignore file's absolute path; it is created empty when it is missing.
    public func ensureIgnoreFile(repoPath: String, target: IgnoreTarget) async throws -> String {
        try await call("ensure_ignore_file", ["repoPath": repoPath, "target": target.rawValue])
    }

    /// `git rm --cached`: the files stay on disk.
    public func untrackFiles(repoPath: String, filePaths: [String]) async throws {
        try await call("untrack_files", ["repoPath": repoPath, "filePaths": filePaths])
    }
}
