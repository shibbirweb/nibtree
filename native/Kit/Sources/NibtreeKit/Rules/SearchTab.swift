/// The tabs of Search Everywhere (`src/lib/search/searchTabs.ts`).
public enum SearchTab: String, Sendable {
    case all, classes, files, symbols, text

    /// In the order of the tabs.
    public static let shown: [SearchTab] = [.all, .classes, .files, .symbols, .text]

    /// Its rows come from the index of symbols.
    var usesSymbols: Bool { self == .all || self == .classes || self == .symbols }
    var usesFiles: Bool { self == .all || self == .files }

    /// What it looks for among the symbols, one question for each.
    var scopes: [SymbolScope] {
        switch self {
        case .all: [.classes, .members]
        case .classes: [.classes]
        case .symbols: [.all]
        case .files, .text: []
        }
    }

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
    func stepped(_ step: Int) -> SearchTab {
        let tabs = Self.shown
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
