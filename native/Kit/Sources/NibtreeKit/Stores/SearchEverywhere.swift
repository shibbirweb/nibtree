import Observation

/// Search Everywhere while it is open (`src/lib/search/FileSearch.svelte`).
@MainActor
@Observable
public final class SearchEverywhere {
    public var query: String {
        didSet {
            if query != oldValue {
                selected = nil
                ask()
                show()
            }
        }
    }
    public private(set) var tab: SearchTab
    /// The highlighted row; nil is the first one.
    public var selected: String?
    /// How the Text tab looks for a text. It begins without any each time.
    public private(set) var options = TextSearchOptions()
    /// The Text tab has its Replace field.
    public private(set) var isReplaceOpen: Bool
    public var replacement = ""
    /// Counts what puts the keyboard into the Replace field.
    public private(set) var replaceTurn = 0
    /// Counts what puts it into the search field.
    public private(set) var queryTurn = 0

    /// Double Shift opened it, which comes back to the tab it was left on.
    let isEverywhere: Bool
    private let recent: [SearchRow]
    private let sources: PopupSources
    private var listed: [SearchPopupRow] = []
    /// The query that the rows of files and symbols answer.
    private var shownQuery = ""

    init(
        _ query: String, tab: SearchTab, isEverywhere: Bool, isReplaceOpen: Bool = false, recent: [SearchRow],
        sources: PopupSources
    ) {
        self.query = query
        self.tab = tab
        self.isEverywhere = isEverywhere
        self.isReplaceOpen = isReplaceOpen
        self.recent = recent
        self.sources = sources
        sources.open { [weak self] in self?.show() }
        sources.replace.join { [weak self] in self?.replaceEnded($0) }
        ask()
        show()
    }

    // MARK: Looking

    /// The rows of Text are those of its search: they come many at a time.
    public var rows: [SearchPopupRow] { tab == .text ? sources.texts.results.rows : listed }

    private func ask() {
        if tab == .text {
            sources.texts.ask(query, options)
        }
        if tab.usesFiles {
            sources.files.ask(query)
        } else {
            sources.files.rest()
        }
        if tab.usesSymbols {
            sources.symbols.open()
        }
        sources.symbols.ask(query, in: tab.scopes)
    }

    /// The texts that the sources of this tab answered last.
    private var answered: [String] {
        (tab.usesFiles ? [sources.files.answered] : [])
            + tab.scopes.map { sources.symbols.found[$0]?.answered ?? "" }
    }

    private func show() {
        guard tab != .text else {
            return
        }
        // The rows before stay until the first of the sources has answered.
        if TypedPlace(query).text.isEmpty || answered.contains(query) {
            shownQuery = query
        }
        let next = SearchPopupRow.rows(
            tab,
            SearchPopupRow.Sources(
                hasQuery: hasQuery, recent: recent, files: sources.files.results,
                symbols: sources.symbols.found.mapValues(\.results)))
        if next != listed {
            listed = next
        }
    }

    /// The rows on the screen answer a query with a text.
    private var hasQuery: Bool { !TypedPlace(shownQuery).text.isEmpty }

    public func switchTo(_ next: SearchTab) {
        if change(to: next) {
            queryTurn += 1
        }
    }

    /// False when it is on that tab already.
    @discardableResult
    private func change(to next: SearchTab) -> Bool {
        guard next != tab else {
            return false
        }
        if tab == .text {
            sources.texts.stop()
        }
        tab = next
        selected = nil
        ask()
        show()
        return true
    }

    /// Tab is 1, Shift+Tab -1.
    public func step(_ step: Int) {
        switchTo(tab.stepped(step))
    }

    public func setOptions(_ next: TextSearchOptions) {
        guard next != options else {
            return
        }
        options = next
        selected = nil
        if tab == .text {
            ask()
        }
    }

    // MARK: Words

    private var texts: SearchTexts {
        let (files, symbols) = (sources.files, sources.symbols)
        var texts = SearchTexts(tab: tab, query: query, hasQuery: hasQuery)
        texts.hasAnswer = answered.contains { !$0.isEmpty }
        texts.files = files.results
        texts.classes = symbols.found[.classes]?.results ?? SourceResults()
        texts.symbols = symbols.found[.all]?.results ?? SourceResults()
        texts.text = sources.texts.results
        texts.isTextRunning = sources.texts.isRunning
        texts.replacing = sources.replace.phase
        texts.fileIndex = files.index.map { index in
            FileSearchProgress(indexed: index.indexed, done: !files.isIndexing, truncated: index.truncated)
        }
        texts.symbolIndex = symbols.index.map { index in
            SymbolSearchProgress(
                files: index.files, symbols: index.symbols, done: !symbols.isIndexing(tab.scopes),
                truncated: index.truncated)
        }
        texts.error = files.error ?? symbols.error
        return texts
    }

    public var status: String { texts.status }
    /// It may still find more.
    var isBusy: Bool {
        switch tab {
        case .text: sources.texts.isRunning
        case .all, .classes, .files, .symbols:
            tab.usesFiles && sources.files.isIndexing || tab.usesSymbols && sources.symbols.isIndexing(tab.scopes)
        }
    }
    public var hasError: Bool { texts.isError }
    public var capped: String? { texts.capped }
    public var emptyText: String { texts.empty }
    public var placeholder: String { SearchTexts.placeholder(tab) }

    // MARK: Picking

    /// The file a row opens and where, from what is typed now; nil when the popup stays.
    public func pick(_ row: SearchPopupRow) -> (path: String, place: TextPlace?)? {
        switch row {
        case .header, .textFile: return nil
        case .file(let file, _): return (file.path, TypedPlace(query).place)
        case .symbol(let symbol, _): return (symbol.path, symbol.place)
        case .textLine(let line): return (line.path, line.place)
        case .more(let tab, _):
            switchTo(tab)
            return nil
        }
    }

    // MARK: Replacing

    /// The arrow before the search field.
    public func toggleReplace() {
        isReplaceOpen.toggle()
        if isReplaceOpen {
            replaceTurn += 1
        } else {
            queryTurn += 1
        }
    }

    /// Replace in Files while the popup is open.
    public func openReplace() {
        change(to: .text)
        isReplaceOpen = true
        replaceTurn += 1
    }

    public var isReplacing: Bool { sources.replace.phase != nil }

    /// There are matches of a query that works.
    public var canReplace: Bool {
        TextResults.isSearchable(query) && sources.texts.results.error == nil && !sources.texts.results.rows.isEmpty
    }

    /// Replaces in every file or in some, after a question. While something is replaced it stops that.
    public func replace(in target: ReplaceTarget) {
        if canReplace || isReplacing {
            sources.replace.press(
                ReplaceInFiles.Order(query: query, options: options, replacement: replacement, target: target))
        }
    }

    private func replaceEnded(_ end: ReplaceInFiles.End) {
        if end == .written, tab == .text {
            ask()
        }
        if tab == .text, isReplaceOpen {
            replaceTurn += 1
        }
    }
}
