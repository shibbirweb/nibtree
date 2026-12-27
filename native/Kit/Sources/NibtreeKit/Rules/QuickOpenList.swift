/// What the first letter typed in Quick Open makes of it (`src/lib/quickOpen/quickOpenModel.ts`).
public enum QuickOpenMode: String, CaseIterable, Sendable {
    case files, commands, line
    /// Of the text in the editor.
    case symbols
    case workspaceSymbols, help

    /// Nothing before the text finds files.
    public var prefix: String {
        switch self {
        case .files: ""
        case .commands: ">"
        case .line: ":"
        case .symbols: "@"
        case .workspaceSymbols: "#"
        case .help: "?"
        }
    }

    public var label: String {
        switch self {
        case .files: "Go to File"
        case .commands: "Show and Run Commands"
        case .line: "Go to Line"
        case .symbols: "Go to Symbol in Editor"
        case .workspaceSymbols: "Go to Symbol in Workspace"
        case .help: "Help"
        }
    }

    /// The mode of what was typed, and the text after its prefix.
    static func read(_ typed: String) -> (mode: QuickOpenMode, text: String) {
        let first = typed.unicodeScalars.first.map { String($0) }
        let mode = allCases.first { $0.prefix == first } ?? .files
        let rest = String(typed.unicodeScalars.dropFirst(mode.prefix.unicodeScalars.count))
        return (mode, SettingValues.trimmed(rest))
    }
}

/// Where the caret of an editor is, both counted from 1, and how long its text is.
struct CaretInfo: Hashable, Sendable {
    let line: Int
    let column: Int
    let lineCount: Int
}

/// The one row of ":".
struct GoToLineRow: Hashable, Sendable {
    let label: String
    /// Nil when there is nowhere to go.
    let target: TextPlace?

    init(_ text: String, _ caret: CaretInfo?) {
        guard let caret else {
            label = "Open a text editor to go to a line"
            target = nil
            return
        }
        let range = "between 1 and \(caret.lineCount)"
        guard !text.isEmpty else {
            label = "Current line: \(caret.line), column \(caret.column). Type a line number \(range)."
            target = nil
            return
        }
        guard let typed = Self.read(text) else {
            label = "Type a line number \(range), then :column if needed"
            target = nil
            return
        }
        let line = min(typed.line, max(1, caret.lineCount))
        label = "Go to line \(line)" + (typed.column.map { ", column \($0)" } ?? "")
        target = TextPlace(line: line, column: typed.column ?? 1)
    }

    /// "120", "120:5" and "120,5". While the column is still to come, "120:" is the line. `LineTarget`, the dialog of
    /// the Code menu, takes no such half.
    static func read(_ text: String) -> (line: Int, column: Int?)? {
        let parts = text.unicodeScalars
            .split(maxSplits: 1, omittingEmptySubsequences: false) { $0 == ":" || $0 == "," }
            .map { SettingValues.trimmed(String($0)) }
        guard let line = number(parts[0]) else {
            return nil
        }
        guard parts.count > 1, !parts[1].isEmpty else {
            return (max(1, line), nil)
        }
        return number(parts[1]).map { (max(1, line), max(1, $0)) }
    }

    /// As long as JavaScript counts exactly.
    private static func number(_ digits: String) -> Int? {
        guard !digits.isEmpty, digits.unicodeScalars.allSatisfy({ ("0"..."9").contains($0) }),
            let number = Int(digits), number < 1 << 53
        else {
            return nil
        }
        return number
    }
}

/// A row of Quick Open.
public enum QuickOpenRow: Hashable, Sendable {
    case file(SearchRow)
    case command(PaletteCommand)
    case line(String, TextPlace)
    case outline(OutlineRow)
    case symbol(SymbolRow)
    case help(QuickOpenMode)
}

/// What Quick Open shows: its rows under their headings, or a sentence in place of them (`quickOpenItems.ts`).
public struct QuickOpenList: Equatable, Sendable {
    public struct Entry: Equatable, Identifiable, Sendable {
        public let id: String
        public let section: String?
        public let row: QuickOpenRow
    }

    public private(set) var entries: [Entry] = []
    /// Said when there are none.
    public private(set) var emptyText = ""

    init(saying words: String = "") {
        emptyText = words
    }

    private mutating func add(_ row: QuickOpenRow, _ id: String, in section: String? = nil) {
        entries.append(Entry(id: id, section: section, row: row))
    }

    /// The ":" mode.
    init(_ line: GoToLineRow) {
        if let target = line.target {
            add(.line(line.label, target), "line")
        } else {
            emptyText = line.label
        }
    }

    /// The "@" mode. `result` is nil until the text was read; `hasFile` says whether there is one.
    init(outline result: OutlineResult?, _ query: String, hasFile: Bool) {
        guard hasFile else {
            emptyText = "Open a file in the editor to go to its symbols"
            return
        }
        guard let result else {
            emptyText = "Reading symbols..."
            return
        }
        guard result.supported else {
            emptyText = "No symbols for this kind of file"
            return
        }
        guard !result.items.isEmpty else {
            emptyText = result.truncated ? "The file is too big to list its symbols" : "No symbols in this file"
            return
        }
        for symbol in OutlineRow.rows(result.items, query) {
            add(.outline(symbol), symbol.id)
        }
        if entries.isEmpty {
            emptyText = "No symbols match"
        }
    }

    /// The "#" mode with something found.
    init(_ symbols: [SymbolRow]) {
        for symbol in symbols {
            add(.symbol(symbol), symbol.id)
        }
    }

    /// The "?" mode: every prefix and what it does.
    static let help: QuickOpenList = {
        var list = QuickOpenList()
        for mode in QuickOpenMode.allCases {
            list.add(.help(mode), "help:\(mode.rawValue)")
        }
        return list
    }()

    /// The ">" mode.
    init(_ commands: PaletteCommands) {
        let hasRecent = !commands.recent.isEmpty
        for command in commands.recent {
            add(.command(command), "r:\(command.id.rawValue)", in: "Recently used")
        }
        for command in commands.others {
            add(.command(command), "c:\(command.id.rawValue)", in: hasRecent ? "Other commands" : nil)
        }
        if entries.isEmpty {
            emptyText = "No commands match"
        }
    }

    /// Files: the recent ones that match, then the others that the core found, each once.
    init(recent: [SearchRow], found: [SearchRow], hasQuery: Bool) {
        var seen: Set<PathKey> = []
        for file in recent {
            seen.insert(PathKey(file.path))
            add(.file(file), "r:\(file.path)", in: "Recently opened")
        }
        for file in found where hasQuery && !seen.contains(PathKey(file.path)) {
            add(.file(file), "f:\(file.path)", in: recent.isEmpty ? nil : "File results")
        }
    }

    /// The order of the recent files: the one on the screen goes last, so that Cmd+P and Return go back to the one
    /// before it.
    static func recentOrder(_ paths: [String], shown: String?) -> [String] {
        guard let shown, paths.contains(where: { WorkspacePaths.isSame($0, shown) }) else {
            return paths
        }
        return paths.filter { !WorkspacePaths.isSame($0, shown) } + [shown]
    }
}
