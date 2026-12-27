/// What a source found for a query: the best rows, and how many there are.
struct SourceResults<Row: Equatable & Sendable>: Equatable, Sendable {
    var rows: [Row] = []
    var matched = 0

    /// "2 files", or how many of them are shown.
    func label(_ thing: CountWords.Thing) -> String {
        matched > rows.count
            ? "Showing the first \(rows.count) of \(CountWords.number(matched))" : CountWords.label(matched, thing)
    }
}

/// A row of Search Everywhere (`src/lib/search/popupRows.ts`).
public enum SearchPopupRow: Hashable, Sendable {
    /// Where a symbol of All stands: the same one is never in both.
    public enum SymbolPart: String, Sendable {
        case classes = "c"
        case symbols = "s"
    }

    case header(String)
    case file(SearchRow, isRecent: Bool)
    case symbol(SymbolRow, SymbolPart)
    /// "14 more", which goes to their tab.
    case more(SearchTab, String)
    /// A file over its matching lines.
    case textFile(TextFileRow)
    case textLine(TextLineRow)

    static let mostInSection = 6

    public var id: String {
        switch self {
        case .header(let label): "h:\(label)"
        case .file(let file, let isRecent): "\(isRecent ? "r" : "f"):\(file.path)"
        case .symbol(let symbol, let part): "\(part.rawValue):\(symbol.id)"
        case .more(let tab, _): "m:\(tab.rawValue)"
        case .textFile(let file): file.id
        case .textLine(let line): line.id
        }
    }

    public var isSelectable: Bool {
        switch self {
        case .header, .textFile: false
        case .file, .symbol, .more, .textLine: true
        }
    }

    /// What the tabs of files and symbols list from.
    struct Sources: Sendable {
        /// The rows on the screen answer a query with a text.
        var hasQuery = false
        var recent: [SearchRow] = []
        var files = SourceResults<SearchRow>()
        var symbols: [SymbolScope: SourceResults<SymbolRow>] = [:]

        subscript(scope: SymbolScope) -> SourceResults<SymbolRow> { symbols[scope] ?? SourceResults() }
    }

    /// What a tab lists. Without a query All and Files have the recent files. Text has its rows from `TextResults`.
    static func rows(_ tab: SearchTab, _ found: Sources) -> [SearchPopupRow] {
        guard found.hasQuery else {
            let rows = tab.usesFiles ? found.recent.map { SearchPopupRow.file($0, isRecent: true) } : []
            return rows.isEmpty ? [] : [.header("Recent Files")] + rows
        }
        switch tab {
        case .all:
            return section("Files", .files, files(found.files), of: found.files.matched)
                + section("Classes", .classes, symbols(found[.classes], .classes), of: found[.classes].matched)
                + section("Symbols", .symbols, symbols(found[.members], .symbols), of: found[.members].matched)
        case .classes: return symbols(found[.classes], .classes)
        case .files: return files(found.files)
        case .symbols: return symbols(found[.all], .symbols)
        case .text: return []
        }
    }

    private static func files(_ found: SourceResults<SearchRow>) -> [SearchPopupRow] {
        found.rows.map { .file($0, isRecent: false) }
    }

    private static func symbols(_ found: SourceResults<SymbolRow>, _ part: SymbolPart) -> [SearchPopupRow] {
        found.rows.map { .symbol($0, part) }
    }

    /// A part of All: its heading, the best rows, and a row for the others.
    private static func section(
        _ label: String, _ tab: SearchTab, _ found: [SearchPopupRow], of matched: Int
    ) -> [SearchPopupRow] {
        guard !found.isEmpty else {
            return []
        }
        let shown = found.prefix(mostInSection)
        let rest = max(matched, found.count) - shown.count
        var rows = [SearchPopupRow.header(label)] + shown
        if rest > 0 {
            rows.append(.more(tab, "\(CountWords.number(rest)) more"))
        }
        return rows
    }
}
