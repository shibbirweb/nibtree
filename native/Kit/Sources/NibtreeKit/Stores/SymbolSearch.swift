import Observation

/// What a popup asks the core for classes, functions and the like. Their index is made the first time a tab needs it,
/// and closes with that of the files. Each scope has questions of its own, so that a slow one holds no other up.
@MainActor
@Observable
public final class SymbolSearch {
    static let mostRows = 50

    /// What was found in a scope.
    struct Found: Equatable, Sendable {
        var results = SourceResults<SymbolRow>()
        /// The text that `results` answer.
        var answered = ""
        /// The index was not done when it gave them.
        var isPartial = false
    }

    private(set) var found: [SymbolScope: Found] = [:]
    private(set) var index: SymbolSearchProgress?
    private(set) var error: String?

    private let files: FileSearch
    @ObservationIgnored private let lines: [SymbolScope: QuestionLine<SymbolSearchResults>]
    /// Hears of every change here.
    @ObservationIgnored var onChange: () -> Void = {}
    @ObservationIgnored private var listening: Task<Void, Never>?

    init(files: FileSearch, retryDelay: Duration = .milliseconds(250)) {
        self.files = files
        lines = Dictionary(
            uniqueKeysWithValues: SymbolScope.allCases.map { ($0, QuestionLine(retryDelay: retryDelay)) })
        for (scope, line) in lines {
            line.question = { [weak self] in self?.question($0, scope) }
            line.take = { [weak self] in self?.take($0, for: $1, scope) ?? true }
            line.fail = { [weak self] in self?.fail($0) }
        }
    }

    /// Whether more may still come in these scopes.
    func isIndexing(_ scopes: [SymbolScope]) -> Bool {
        index.map { !$0.done } ?? false || scopes.contains { found[$0]?.isPartial == true }
    }

    /// A tab that shows symbols is on the screen. The files have to be open.
    func open() {
        guard files.isOpen, listening == nil else {
            return
        }
        let (workspace, roots) = (files.workspace, files.roots)
        listening = files.calls.open { [client = workspace.client, window = workspace.windowLabel] in
            client.symbolSearchOpen(workspaceRoots: roots, window: window)
        } hear: { [weak self] news in
            self?.hear(news)
        }
    }

    /// The popup closes. The files tell the core.
    func close() {
        onChange = {}
        for line in lines.values {
            line.close()
        }
        listening?.cancel()
        listening = nil
        (found, index, error) = ([:], nil, nil)
    }

    /// Looks for a text in some scopes, and in no other one anymore.
    func ask(_ typed: String, in scopes: [SymbolScope]) {
        guard listening != nil else {
            return
        }
        let isWanted = !TypedPlace(typed).text.isEmpty
        for (scope, line) in lines {
            guard scopes.contains(scope) else {
                line.ask("", isWanted: false)
                continue
            }
            if typed != line.text {
                line.ask(typed, isWanted: isWanted)
            }
        }
    }

    private func question(
        _ typed: String, _ scope: SymbolScope
    ) -> QuestionLine<SymbolSearchResults>.Question {
        let (workspace, roots, most) = (files.workspace, files.roots, Self.mostRows)
        return { [client = workspace.client, window = workspace.windowLabel] in
            try await client.symbolSearchQuery(
                workspaceRoots: roots, query: typed, scope: scope, limit: most, window: window)
        }
    }

    private func take(_ reply: SymbolSearchResults, for typed: String, _ scope: SymbolScope) -> Bool {
        found[scope] = Found(
            results: SourceResults(
                rows: SymbolRow.rows(reply.items, in: files.workspace.folders), matched: reply.matched),
            answered: typed, isPartial: !reply.done)
        index = SymbolSearchProgress(
            files: reply.files, symbols: reply.symbols, done: reply.done, truncated: reply.truncated)
        error = nil
        onChange()
        return reply.done
    }

    private func hear(_ news: IndexCalls.News<SymbolSearchProgress>) {
        guard listening != nil else {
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
            for line in lines.values {
                line.hearNews()
            }
        case .failed(let error): fail(error)
        }
    }

    private func fail(_ problem: any Error) {
        guard listening != nil, !(problem is CancellationError) else {
            return
        }
        error = WorkspaceStore.message(problem)
        onChange()
    }
}
