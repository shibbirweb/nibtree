import Observation

/// Find in Files: a search whose lines come while it runs (`runText` in `src/lib/search/searchQueries.svelte.ts`). A
/// new one ends the one before, whose rows stay until the new one has something to say.
@MainActor
@Observable
public final class TextSearch {
    private(set) var results = TextResults()
    private(set) var isRunning = false

    private let workspace: WorkspaceStore
    /// The number of the last search. What an older one still sends is dropped.
    @ObservationIgnored private var searchId = 0
    @ObservationIgnored private var reading: Task<Void, Never>?

    init(workspace: WorkspaceStore) {
        self.workspace = workspace
    }

    func ask(_ query: String, _ options: TextSearchOptions) {
        guard TextResults.isSearchable(query), !workspace.folders.isEmpty else {
            stop()
            results = TextResults()
            return
        }
        reading?.cancel()
        let searchId = SearchNumbers.next()
        self.searchId = searchId
        isRunning = true
        let stream = workspace.client.textSearch(
            workspaceRoots: workspace.folders.map(\.root), searchId: searchId, query: query, options: options,
            window: workspace.windowLabel)
        // Read outside of the main thread: there may be many of them.
        let batches = stream.messages.compactMap { (message: CoreMessage) async -> TextSearchBatch? in
            message.decoded(as: TextSearchBatch.self)
        }
        reading = Task { [weak self] in
            var isFirst = true
            for await batch in batches {
                self?.take(batch, of: searchId, isFirst: isFirst)
                isFirst = false
            }
            let end = await stream.reply.result
            self?.ended(end, searchId)
        }
    }

    /// Its tab is left, or the popup closes: the search ends, and its rows stay.
    func stop() {
        reading?.cancel()
        reading = nil
        guard isRunning else {
            return
        }
        isRunning = false
        // Closing the index stops only what the core has by then. A number does that in any order.
        searchId = SearchNumbers.next()
        Task { [client = workspace.client, window = workspace.windowLabel, searchId = searchId] in
            try? await client.textSearchCancel(searchId: searchId, window: window)
        }
    }

    func close() {
        stop()
        results = TextResults()
    }

    private func take(_ batch: TextSearchBatch, of searchId: Int, isFirst: Bool) {
        guard searchId == self.searchId else {
            return
        }
        if isFirst {
            results = TextResults()
        }
        results.add(batch, in: workspace.folders)
        if batch.done {
            isRunning = false
        }
    }

    private func ended(_ end: Result<JSONValue, any Error>, _ searchId: Int) {
        guard searchId == self.searchId, isRunning else {
            return
        }
        isRunning = false
        if case .failure(let error) = end {
            results = TextResults(error: WorkspaceStore.message(error))
        }
    }
}
