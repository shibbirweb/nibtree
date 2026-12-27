/// The tabs of Search Everywhere (`src/lib/search/searchTabs.ts`).
public enum SearchTab: String, Sendable {
    case all, classes, files, symbols, text

    /// The ones that find something now. Part 26 brings the others.
    public static let shown: [SearchTab] = [.all, .files]

    public var label: String {
        switch self {
        case .all: "All"
        case .classes: "Classes"
        case .files: "Files"
        case .symbols: "Symbols"
        case .text: "Text"
        }
    }

    /// The command whose keys open it; none for All, which double Shift opens.
    public var command: CommandId? {
        switch self {
        case .all: nil
        case .classes: .editGoToClass
        case .files: .searchFiles
        case .symbols: .editGoToSymbol
        case .text: .editFindInFiles
        }
    }

    /// The next tab for 1, the one before for -1, going round.
    func stepped(_ step: Int, in tabs: [SearchTab] = SearchTab.shown) -> SearchTab {
        let index = tabs.firstIndex(of: self) ?? 0
        return tabs[(index + step + tabs.count) % tabs.count]
    }

    /// The tab that a command goes to while the popup is open. Elsewhere Go to File opens Quick Open.
    public init?(for command: CommandId) {
        switch command {
        case .editGoToFile, .searchFiles: self = .files
        case .editGoToClass: self = .classes
        case .editGoToSymbol: self = .symbols
        case .editFindInFiles, .editReplaceInFiles: self = .text
        default: return nil
        }
    }

    static let longestSelection = 200

    /// What the popup looks for at first: the text that is selected, unless it is blank, long or has several lines.
    static func query(ofSelection selected: String) -> String {
        let isUsable = !SettingValues.trimmed(selected).isEmpty && !selected.utf8.contains(UInt8(ascii: "\n"))
            && selected.utf16.count <= longestSelection
        return isUsable ? selected : ""
    }
}

/// What a source found for a query: the best rows, and how many there are.
struct SourceResults: Equatable, Sendable {
    var rows: [SearchRow] = []
    var matched = 0

    /// "2 files", or how many of them are shown.
    func label(_ thing: CountWords.Thing) -> String {
        matched > rows.count
            ? "Showing the first \(rows.count) of \(CountWords.number(matched))" : CountWords.label(matched, thing)
    }
}

/// A row of Search Everywhere (`src/lib/search/popupRows.ts`).
public enum SearchPopupRow: Hashable, Sendable {
    case header(String)
    case file(SearchRow, isRecent: Bool)
    /// "14 more", which goes to their tab.
    case more(SearchTab, String)

    static let mostInSection = 6

    public var id: String {
        switch self {
        case .header(let label): "h:\(label)"
        case .file(let file, let isRecent): "\(isRecent ? "r" : "f"):\(file.path)"
        case .more(let tab, _): "m:\(tab.rawValue)"
        }
    }

    public var isSelectable: Bool {
        if case .header = self { false } else { true }
    }

    /// What a tab lists. Without a query All and Files have the recent files.
    static func rows(_ tab: SearchTab, hasQuery: Bool, recent: [SearchRow], files: SourceResults) -> [SearchPopupRow] {
        switch tab {
        case .all, .files:
            guard hasQuery else {
                let rows = recent.map { SearchPopupRow.file($0, isRecent: true) }
                return rows.isEmpty ? [] : [.header("Recent Files")] + rows
            }
            return tab == .files
                ? files.rows.map { SearchPopupRow.file($0, isRecent: false) } : section("Files", .files, files)
        case .classes, .symbols, .text:
            return []
        }
    }

    /// A part of All: its heading, the best rows, and a row for the others.
    private static func section(_ label: String, _ tab: SearchTab, _ found: SourceResults) -> [SearchPopupRow] {
        guard !found.rows.isEmpty else {
            return []
        }
        let shown = found.rows.prefix(mostInSection)
        let rest = max(found.matched, found.rows.count) - shown.count
        var rows = [SearchPopupRow.header(label)] + shown.map { SearchPopupRow.file($0, isRecent: false) }
        if rest > 0 {
            rows.append(.more(tab, "\(CountWords.number(rest)) more"))
        }
        return rows
    }
}

/// The words around the results (`src/lib/search/searchTexts.ts`).
struct SearchTexts {
    let tab: SearchTab
    /// The rows answer a query with a text, not only ":42".
    let hasQuery: Bool
    let files: SourceResults
    let index: FileSearchProgress?
    let error: String?

    private var isIndexing: Bool { index.map { !$0.done } ?? false }

    var status: String {
        if let error {
            return error
        }
        if let index, isIndexing {
            return Self.indexing(index)
        }
        return hasQuery && tab == .files ? files.label(.file) : ""
    }

    static func indexing(_ index: FileSearchProgress) -> String {
        "Indexing \(CountWords.label(index.indexed, .file))..."
    }

    /// Said when the index has less than the workspace.
    var capped: String? {
        index.flatMap { index in
            index.truncated ? "Only the first \(CountWords.number(index.indexed)) files are searched" : nil
        }
    }

    var empty: String {
        if !hasQuery {
            return "No recent files"
        }
        if isIndexing {
            return "Indexing..."
        }
        return tab == .files ? "No files match" : "Nothing found"
    }

    /// The current app says "Search files, classes and symbols" for All, which part 26 makes true.
    static func placeholder(_ tab: SearchTab) -> String {
        switch tab {
        case .all: "Search files by name"
        case .classes: "Search classes by name"
        case .files: "Search files by name (use : for a line)"
        case .symbols: "Search functions, methods and constants"
        case .text: "Search file contents"
        }
    }
}
