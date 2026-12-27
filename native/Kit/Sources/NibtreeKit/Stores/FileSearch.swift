import Observation

/// What a popup asks the core for files (`src/lib/quickOpen/quickOpenSearch.svelte.ts`): the index of the window's
/// files, which is made or taken again when the popup opens, and the files that match. Rows stay until the next ones
/// are there, and only the answer to the last question counts. One for each window; one popup at a time uses it.
@MainActor
@Observable
public final class FileSearch {
    static let mostRows = 50

    private(set) var results = SourceResults<SearchRow>()
    /// The text that `results` answer.
    private(set) var answered = ""
    private(set) var index: FileSearchProgress?
    private(set) var error: String?
    /// The index was not done when it gave `results`, so there may be more.
    private var isPartial = false

    let workspace: WorkspaceStore
    /// Also for the index of symbols, which closes with this one.
    @ObservationIgnored let calls = IndexCalls()
    @ObservationIgnored private let line: QuestionLine<FileSearchResults>
    /// Hears of every change here.
    @ObservationIgnored private var onChange: () -> Void = {}
    @ObservationIgnored private(set) var isOpen = false
    @ObservationIgnored private var listening: Task<Void, Never>?

    public convenience init(workspace: WorkspaceStore) {
        self.init(workspace: workspace, retryDelay: .milliseconds(250))
    }

    init(workspace: WorkspaceStore, retryDelay: Duration) {
        self.workspace = workspace
        line = QuestionLine(retryDelay: retryDelay)
        line.question = { [weak self] in self?.question($0) }
        line.take = { [weak self] in self?.take($0, for: $1) ?? true }
        line.fail = { [weak self] in self?.fail($0) }
    }

    var roots: [String] { workspace.folders.map(\.root) }

    var isIndexing: Bool { isPartial || index.map { !$0.done } ?? false }

    /// A popup opens.
    func open(onChange: @escaping () -> Void) {
        close()
        self.onChange = onChange
        guard !workspace.folders.isEmpty else {
            return
        }
        isOpen = true
        listening = calls.open { [client = workspace.client, window = workspace.windowLabel, roots = roots] in
            client.fileSearchOpen(workspaceRoots: roots, window: window)
        } hear: { [weak self] news in
            self?.hear(news)
        }
    }

    /// The popup closes: nothing runs any more, and what was found goes.
    func close() {
        onChange = {}
        line.close()
        // That ends the messages.
        listening?.cancel()
        listening = nil
        (results, answered, isPartial, index, error) = (SourceResults(), "", false, nil, nil)
        guard isOpen else {
            return
        }
        isOpen = false
        calls.close { [client = workspace.client, window = workspace.windowLabel] in
            try? await client.fileSearchClose(window: window)
        }
    }

    /// Looks for a text, which may have a line at its end.
    func ask(_ typed: String) {
        guard isOpen, typed != line.text else {
            return
        }
        let isWanted = !TypedPlace(typed).text.isEmpty
        if !isWanted {
            (results, answered, isPartial) = (SourceResults(), typed, false)
        }
        line.ask(typed, isWanted: isWanted)
    }

    /// Nothing on the screen needs files now. The ones that were found stay for when it does again.
    func rest() {
        line.ask("", isWanted: false)
    }

    private func question(_ typed: String) -> QuestionLine<FileSearchResults>.Question {
        { [client = workspace.client, window = workspace.windowLabel, roots = roots, most = Self.mostRows] in
            try await client.fileSearchQuery(workspaceRoots: roots, query: typed, limit: most, window: window)
        }
    }

    private func take(_ found: FileSearchResults, for typed: String) -> Bool {
        results = SourceResults(rows: SearchRow.rows(found.items, in: workspace.folders), matched: found.matched)
        answered = typed
        isPartial = !found.done
        index = FileSearchProgress(indexed: found.indexed, done: found.done, truncated: found.truncated)
        error = nil
        onChange()
        return found.done
    }

    private func hear(_ news: IndexCalls.News<FileSearchProgress>) {
        guard isOpen else {
            return
        }
        switch news {
        case .opened(let progress):
            if index == nil {
                index = progress
                onChange()
            }
        case .message(let progress):
            if progress != index {
                index = progress
                onChange()
            }
            // Also with the same number: a file may have another name.
            line.hearNews()
        case .failed(let error): fail(error)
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
