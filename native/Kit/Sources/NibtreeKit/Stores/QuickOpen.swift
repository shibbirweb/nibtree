import Observation

/// Quick Open while it is open (`src/lib/quickOpen/QuickOpen.svelte`): files, or after a prefix commands, a line,
/// symbols and help.
@MainActor
@Observable
public final class QuickOpen {
    /// What a picked row asks the window for. Another prefix is no reason to close.
    public enum Pick: Hashable, Sendable {
        case file(String, at: TextPlace?)
        case command(CommandId)
        case place(TextPlace)
    }

    /// What is typed, with its prefix.
    public var typed: String {
        didSet {
            if typed != oldValue {
                read()
            }
        }
    }
    public private(set) var list = QuickOpenList()
    public private(set) var mode = QuickOpenMode.files

    /// As they were when it opened, with the editor behind it as the one with the keyboard.
    private let commands: [CommandView]
    private let recentCommands: [String]
    private let recentFiles: [SearchRow]
    private let caret: CaretInfo?
    private let hasFolders: Bool
    private let sources: PopupSources
    /// The symbols of the editor behind it.
    private let outline: EditorOutline
    @ObservationIgnored private var text = ""

    init(
        _ typed: String, commands: [CommandView], recentCommands: [String], recentFiles: [SearchRow],
        caret: CaretInfo?, outline: EditorOutline, hasFolders: Bool, sources: PopupSources
    ) {
        self.typed = typed
        self.commands = commands
        self.recentCommands = recentCommands
        self.recentFiles = recentFiles
        self.caret = caret
        self.hasFolders = hasFolders
        self.outline = outline
        self.sources = sources
        read()
    }

    private func read() {
        (mode, text) = QuickOpenMode.read(typed)
        if mode == .files || mode == .workspaceSymbols, !sources.files.isOpen {
            sources.open { [weak self] in self?.show() }
        }
        if mode == .files {
            sources.files.ask(text)
        } else {
            sources.files.rest()
        }
        if mode == .workspaceSymbols {
            sources.symbols.open()
        }
        sources.symbols.ask(text, in: mode == .workspaceSymbols ? [.all] : [])
        if mode == .symbols {
            outline.read { [weak self] in self?.show() }
        }
        show()
    }

    private func show() {
        let next = makeList()
        if next != list {
            list = next
        }
    }

    private func makeList() -> QuickOpenList {
        switch mode {
        case .files: return files
        case .commands: return QuickOpenList(PaletteCommands(commands, query: text, recent: recentCommands))
        case .line: return QuickOpenList(GoToLineRow(text, caret))
        case .symbols: return QuickOpenList(outline: outline.result, text, hasFile: outline.hasFile)
        case .workspaceSymbols: return symbols
        case .help: return .help
        }
    }

    private var files: QuickOpenList {
        guard hasFolders else {
            return QuickOpenList(saying: "Open a folder to search its files, or type > for commands")
        }
        let query = TypedPlace(text).text
        let list = QuickOpenList(
            recent: SearchRow.matching(recentFiles, query), found: sources.files.results.rows, hasQuery: !query.isEmpty)
        if !list.entries.isEmpty {
            return list
        }
        if query.isEmpty {
            return QuickOpenList(saying: "No recent files. Type to search files by name.")
        }
        if sources.files.isIndexing {
            return QuickOpenList(saying: "Indexing...")
        }
        // Nothing is said before the first answer: it comes at once.
        return QuickOpenList(saying: TypedPlace(sources.files.answered).text.isEmpty ? "" : "No files match")
    }

    private var symbols: QuickOpenList {
        guard hasFolders else {
            return QuickOpenList(saying: "Open a folder to search its symbols")
        }
        guard !text.isEmpty else {
            return QuickOpenList(saying: "Type a class, function or constant name")
        }
        let found = sources.symbols.found[.all]
        if let rows = found?.results.rows, !rows.isEmpty {
            return QuickOpenList(rows)
        }
        if sources.symbols.isIndexing([.all]) {
            return QuickOpenList(saying: "Indexing symbols...")
        }
        return QuickOpenList(saying: found?.answered.isEmpty == false ? "No symbols match" : "")
    }

    private var error: String? { sources.files.error ?? sources.symbols.error ?? outline.error }

    public var status: String {
        if let error {
            return error
        }
        if mode == .files, sources.files.isIndexing, let index = sources.files.index {
            return SearchTexts.indexing(index)
        }
        if mode == .workspaceSymbols, sources.symbols.isIndexing([.all]), let index = sources.symbols.index {
            return SearchTexts.indexing(index)
        }
        return mode.label
    }

    public var hasError: Bool { error != nil }

    /// What a row does; nil when the popup stays.
    public func pick(_ entryId: String) -> Pick? {
        switch list.entries.first(where: { $0.id == entryId })?.row {
        case .file(let file)?:
            // From what is typed now, also while its answer is on the way.
            return .file(file.path, at: TypedPlace(text).place)
        case .command(let command)?:
            guard command.isEnabled else {
                return nil
            }
            if command.id == .editGoToFile {
                typed = ""
                return nil
            }
            return .command(command.id)
        case .line(_, let place)?: return .place(place)
        case .outline(let symbol)?: return .place(symbol.place)
        case .symbol(let symbol)?: return .file(symbol.path, at: symbol.place)
        case .help(let mode)?:
            typed = mode.prefix
            return nil
        case nil: return nil
        }
    }
}
