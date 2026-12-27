import Observation

/// Quick Open while it is open (`src/lib/quickOpen/QuickOpen.svelte`): files, or commands, a line and help after a
/// prefix.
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
    private let search: FileSearch
    @ObservationIgnored private var text = ""

    init(
        _ typed: String, commands: [CommandView], recentCommands: [String], recentFiles: [SearchRow],
        caret: CaretInfo?, hasFolders: Bool, search: FileSearch
    ) {
        self.typed = typed
        self.commands = commands
        self.recentCommands = recentCommands
        self.recentFiles = recentFiles
        self.caret = caret
        self.hasFolders = hasFolders
        self.search = search
        read()
    }

    private func read() {
        (mode, text) = QuickOpenMode.read(typed)
        if mode == .files {
            if !search.isOpen {
                search.open { [weak self] in self?.show() }
            }
            search.ask(text)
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
        case .help: return .help
        }
    }

    private var files: QuickOpenList {
        guard hasFolders else {
            return QuickOpenList(saying: "Open a folder to search its files, or type > for commands")
        }
        let query = TypedPlace(text).text
        let list = QuickOpenList(
            recent: SearchRow.matching(recentFiles, query), found: search.results.rows, hasQuery: !query.isEmpty)
        if !list.entries.isEmpty {
            return list
        }
        if query.isEmpty {
            return QuickOpenList(saying: "No recent files. Type to search files by name.")
        }
        if search.isIndexing {
            return QuickOpenList(saying: "Indexing...")
        }
        // Nothing is said before the first answer: it comes at once.
        return QuickOpenList(saying: TypedPlace(search.answered).text.isEmpty ? "" : "No files match")
    }

    public var status: String {
        if let error = search.error {
            return error
        }
        if mode == .files, search.isIndexing, let index = search.index {
            return SearchTexts.indexing(index)
        }
        return mode.label
    }

    public var hasError: Bool { search.error != nil }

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
        case .help(let mode)?:
            typed = mode.prefix
            return nil
        case nil: return nil
        }
    }
}
