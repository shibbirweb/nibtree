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

    // MARK: Symbols

    /// Starts the index of a window's classes, functions and so on, or takes the one that is still there. It answers at
    /// once and goes on telling how far it is, until the reader stops or `fileSearchClose`.
    public func symbolSearchOpen(workspaceRoots: [String], window: String) -> CoreStream<SymbolSearchProgress> {
        stream(
            "symbol_search_open", ["workspaceRoots": workspaceRoots], channel: "progress", staysOpen: true,
            window: window)
    }

    /// The symbols that match, the best first. It never waits for the index.
    public func symbolSearchQuery(
        workspaceRoots: [String], query: String, scope: SymbolScope, limit: Int, window: String
    ) async throws -> SymbolSearchResults {
        try await call(
            "symbol_search_query",
            ["workspaceRoots": workspaceRoots, "query": query, "scope": scope, "limit": limit], window: window)
    }

    /// The symbols of a text, read as the language of `filePath`.
    public func documentSymbols(filePath: String, text: String) async throws -> OutlineResult {
        try await call("document_symbols", ["filePath": filePath, "text": text])
    }

    // MARK: Text

    /// Looks for a text in the files. What it finds comes in messages (`TextSearchBatch`), and the reply says that they
    /// are over. A newer `searchId` of the window stops it.
    public func textSearch(
        workspaceRoots: [String], searchId: Int, query: String, options: TextSearchOptions, window: String
    ) -> CoreStream<JSONValue> {
        stream(
            "text_search",
            ["workspaceRoots": workspaceRoots, "searchId": searchId, "query": query, "options": options],
            channel: "results", window: window)
    }

    /// Stops every search with a lower number.
    public func textSearchCancel(searchId: Int, window: String) async throws {
        try await call("text_search_cancel", ["searchId": searchId], window: window)
    }

    /// Replaces in the files on disk, or only counts. A newer `replaceId` of the window stops it after the file it is
    /// on.
    public func replaceInFiles(
        workspaceRoots: [String], replaceId: Int, request: ReplaceRequest, window: String
    ) async throws -> ReplaceOutcome {
        try await call(
            "replace_in_files", ["workspaceRoots": workspaceRoots, "replaceId": replaceId, "request": request],
            window: window)
    }

    /// Stops every replace with a lower number.
    public func replaceInFilesCancel(replaceId: Int, window: String) async throws {
        try await call("replace_in_files_cancel", ["replaceId": replaceId], window: window)
    }
}
