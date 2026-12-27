/// The words around the results of Search Everywhere (`src/lib/search/searchTexts.ts`).
struct SearchTexts {
    let tab: SearchTab
    /// As it is typed.
    var query = ""
    /// The rows answer a query with a text, not only ":42".
    var hasQuery = false
    /// The first answer came: before it nobody knows whether anything matches.
    var hasAnswer = true
    var files = SourceResults<SearchRow>()
    var classes = SourceResults<SymbolRow>()
    var symbols = SourceResults<SymbolRow>()
    var text = TextResults()
    var isTextRunning = false
    var replacing: ReplacePhase?
    var fileIndex: FileSearchProgress?
    var symbolIndex: SymbolSearchProgress?
    var error: String?

    private var isIndexingFiles: Bool { tab.usesFiles && fileIndex?.done == false }
    private var isIndexingSymbols: Bool { tab.usesSymbols && symbolIndex?.done == false }

    var status: String {
        if tab == .text {
            return replacing?.status ?? text.status(isRunning: isTextRunning)
        }
        if let error {
            return error
        }
        if let fileIndex, isIndexingFiles {
            return Self.indexing(fileIndex)
        }
        if let symbolIndex, isIndexingSymbols {
            return Self.indexing(symbolIndex)
        }
        guard hasQuery else {
            return ""
        }
        switch tab {
        case .files: return files.label(.file)
        case .classes: return classes.label(.class)
        case .symbols: return symbols.label(.symbol)
        case .all, .text: return ""
        }
    }

    static func indexing(_ index: FileSearchProgress) -> String {
        "Indexing \(CountWords.label(index.indexed, .file))..."
    }

    static func indexing(_ index: SymbolSearchProgress) -> String {
        "Indexing symbols in \(CountWords.label(index.files, .file))..."
    }

    /// The status is said in the color of a warning.
    var isError: Bool { tab == .text ? text.error != nil : error != nil }

    /// Said when an index has less than the workspace.
    var capped: String? {
        if tab.usesFiles || tab == .text, let fileIndex, fileIndex.truncated {
            return "Only the first \(CountWords.number(fileIndex.indexed)) files are searched"
        }
        if tab.usesSymbols, let symbolIndex, symbolIndex.truncated {
            return "Only the first \(CountWords.number(symbolIndex.symbols)) symbols are kept"
        }
        return nil
    }

    var empty: String {
        if tab == .text {
            guard TextResults.isSearchable(query) else {
                return "Type at least 2 characters to search file contents"
            }
            return text.error ?? (isTextRunning ? "Searching..." : "No matches")
        }
        guard hasQuery else {
            switch tab {
            case .classes: return "Type a class, interface or type name"
            case .symbols: return "Type a function, method or constant name (Cart.add works too)"
            case .all, .files, .text: return "No recent files"
            }
        }
        if isIndexingFiles || isIndexingSymbols {
            return "Indexing..."
        }
        guard hasAnswer else {
            return ""
        }
        switch tab {
        case .classes: return "No classes match"
        case .files: return "No files match"
        case .symbols: return "No symbols match"
        case .all, .text: return "Nothing found"
        }
    }

    static func placeholder(_ tab: SearchTab) -> String {
        switch tab {
        case .all: "Search files, classes and symbols"
        case .classes: "Search classes by name"
        case .files: "Search files by name (use : for a line)"
        case .symbols: "Search functions, methods and constants"
        case .text: "Search file contents"
        }
    }
}
