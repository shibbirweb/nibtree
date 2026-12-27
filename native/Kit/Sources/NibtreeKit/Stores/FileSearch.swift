import Observation

/// What a popup asks the core for files (`src/lib/quickOpen/quickOpenSearch.svelte.ts`): the index of the window's
/// files, which is made or taken again when the popup opens, and the files that match. Rows stay until the next ones
/// are there, and only the answer to the last question counts. One for each window; one popup at a time uses it.
@MainActor
@Observable
public final class FileSearch {
    static let mostRows = 50

    private(set) var results = SourceResults()
    /// The text that `results` answer.
    private(set) var answered = ""
    private(set) var index: FileSearchProgress?
    private(set) var error: String?
    /// The index was not done when it gave `results`, so there may be more.
    private var isPartial = false

    private let workspace: WorkspaceStore
    /// While the index grows it is asked again after so long, also when a message is missed.
    private let retryDelay: Duration
    /// Hears of every change here.
    @ObservationIgnored private var onChange: () -> Void = {}
    @ObservationIgnored private(set) var isOpen = false
    @ObservationIgnored private var text = ""
    @ObservationIgnored private var question = 0
    @ObservationIgnored private var asking: Task<Void, Never>?
    /// The core works on the question, and there was news of the index meanwhile.
    @ObservationIgnored private var isAsking = false
    @ObservationIgnored private var hasNews = false
    @ObservationIgnored private var listening: Task<Void, Never>?
    /// The last call that opens or closes the index: the core has to get them in their order.
    @ObservationIgnored private var calling: Task<Void, Never>?

    public convenience init(workspace: WorkspaceStore) {
        self.init(workspace: workspace, retryDelay: .milliseconds(250))
    }

    init(workspace: WorkspaceStore, retryDelay: Duration) {
        self.workspace = workspace
        self.retryDelay = retryDelay
    }

    private var roots: [String] { workspace.folders.map(\.root) }

    var isIndexing: Bool { isPartial || index.map { !$0.done } ?? false }

    /// A popup opens.
    func open(onChange: @escaping () -> Void) {
        close()
        self.onChange = onChange
        guard !workspace.folders.isEmpty else {
            return
        }
        isOpen = true
        let (client, window, roots) = (workspace.client, workspace.windowLabel, roots)
        let opening = Task { [before = calling] () -> CoreStream<FileSearchProgress> in
            await before?.value
            return client.fileSearchOpen(workspaceRoots: roots, window: window)
        }
        calling = Task {
            _ = try? await opening.value.reply.value
        }
        listening = Task { [weak self] in
            let stream = await opening.value
            Task { [weak self] in
                do {
                    let progress = try await stream.reply.value
                    self?.opened(progress)
                } catch {
                    self?.fail(error)
                }
            }
            for await message in stream.messages {
                if case .json(let json) = message,
                    let progress = try? CoreJSON.decode(FileSearchProgress.self, from: json) {
                    self?.heard(progress)
                }
            }
        }
    }

    /// The popup closes: nothing runs any more, and what was found goes.
    func close() {
        onChange = {}
        asking?.cancel()
        // That ends the messages.
        listening?.cancel()
        (asking, listening, isAsking, hasNews, text) = (nil, nil, false, false, "")
        question += 1
        (results, answered, isPartial, index, error) = (SourceResults(), "", false, nil, nil)
        guard isOpen else {
            return
        }
        isOpen = false
        calling = Task { [before = calling, client = workspace.client, window = workspace.windowLabel] in
            await before?.value
            try? await client.fileSearchClose(window: window)
        }
    }

    /// Looks for a text, which may have a line at its end.
    func ask(_ typed: String) {
        guard isOpen, typed != text else {
            return
        }
        text = typed
        if TypedPlace(typed).text.isEmpty {
            asking?.cancel()
            isAsking = false
            question += 1
            (results, answered, isPartial) = (SourceResults(), typed, false)
        } else {
            send()
        }
    }

    private func send() {
        asking?.cancel()
        question += 1
        let (question, typed) = (question, text)
        let (client, window, roots) = (workspace.client, workspace.windowLabel, roots)
        asking = Task { [weak self, retryDelay = self.retryDelay] in
            while !Task.isCancelled {
                self?.isAsking = true
                do {
                    let found = try await client.fileSearchQuery(
                        workspaceRoots: roots, query: typed, limit: Self.mostRows, window: window)
                    guard let self, question == self.question else {
                        return
                    }
                    isAsking = false
                    take(found, for: typed)
                    if found.done, !hasNews {
                        return
                    }
                    hasNews = false
                } catch {
                    if let self, question == self.question {
                        isAsking = false
                        fail(error)
                    }
                    return
                }
                try? await Task.sleep(for: retryDelay)
            }
        }
    }

    private func take(_ found: FileSearchResults, for typed: String) {
        results = SourceResults(
            rows: SearchRow.rows(found.items, in: workspace.folders), matched: found.matched)
        answered = typed
        isPartial = !found.done
        index = FileSearchProgress(indexed: found.indexed, done: found.done, truncated: found.truncated)
        error = nil
        onChange()
    }

    /// Messages may overtake the answer to `open`; they are newer.
    private func opened(_ progress: FileSearchProgress) {
        if isOpen, index == nil {
            index = progress
            onChange()
        }
    }

    private func heard(_ progress: FileSearchProgress) {
        guard isOpen else {
            return
        }
        if progress != index {
            index = progress
            onChange()
        }
        // Also with the same number: a file may have another name.
        if TypedPlace(text).text.isEmpty {
            return
        }
        if isAsking {
            // Its answer comes first, or a slow one would never be seen.
            hasNews = true
        } else {
            send()
        }
    }

    private func fail(_ problem: any Error) {
        guard isOpen, !(problem is CancellationError) else {
            return
        }
        error = WorkspaceStore.message(problem)
        onChange()
    }
}
