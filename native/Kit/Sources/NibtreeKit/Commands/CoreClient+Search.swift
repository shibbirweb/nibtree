extension CoreClient {
    /// Starts the index of a window's files, or takes the one that is still there. It answers at once and goes on
    /// telling how far it is, until the reader stops or `fileSearchClose`.
    public func fileSearchOpen(workspaceRoots: [String], window: String) -> CoreStream<FileSearchProgress> {
        stream(
            "file_search_open", ["workspaceRoots": workspaceRoots], channel: "progress", staysOpen: true,
            window: window)
    }

    /// The files that match, the best first. It never waits for the index.
    public func fileSearchQuery(
        workspaceRoots: [String], query: String, limit: Int, window: String
    ) async throws -> FileSearchResults {
        try await call(
            "file_search_query", ["workspaceRoots": workspaceRoots, "query": query, "limit": limit], window: window)
    }

    /// The index stays for a while, so that the next popup has it at once.
    public func fileSearchClose(window: String) async throws {
        try await call("file_search_close", window: window)
    }
}
