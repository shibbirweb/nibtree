/// A file in a popup that searches (`src/lib/search/fileSearchModel.ts`).
public struct SearchRow: Hashable, Sendable {
    /// Absolute.
    public let path: String
    public let name: MarkedText
    /// The folder below the workspace folder, led by that one's name when there are several.
    public let folder: MarkedText

    static let mostRecent = 50

    init(path: String, name: MarkedText, folder: MarkedText) {
        self.path = path
        self.name = name
        self.folder = folder
    }

    /// `indices` are the places in `relativePath` that match.
    private init(path: String, relativePath: String, folderName: String?, indices: [Int]) {
        let parts = FilePath.split(relativePath)
        let start = parts.directory.isEmpty ? 0 : parts.directory.unicodeScalars.count + 1
        let inside = MarkedText(parts.directory, indices)
        self.path = path
        name = MarkedText(parts.name, indices, offset: start)
        folder = folderName.map { inside.behind(parts.directory.isEmpty ? $0 : "\($0)/") } ?? inside
    }

    /// What the core found.
    static func rows(_ items: [FileSearchItem], in folders: [WorkspaceFolder]) -> [SearchRow] {
        items.map { item in
            let folder = folders.count > 1 ? folders.first { WorkspacePaths.isSame($0.root, item.root) } : nil
            return SearchRow(
                path: item.path, relativePath: item.relativePath, folderName: folder?.name, indices: item.indices)
        }
    }

    /// Rows for absolute paths; the ones outside of every folder are left out.
    static func rows(of paths: [String], in folders: [WorkspaceFolder]) -> [SearchRow] {
        paths.compactMap { path in
            guard let folder = WorkspacePaths.folder(for: path, in: folders),
                !WorkspacePaths.isSame(folder.root, path)
            else {
                return nil
            }
            return SearchRow(
                path: path, relativePath: WorkspacePaths.relative(to: folder.root, path),
                folderName: folders.count > 1 ? folder.name : nil, indices: [])
        }
    }

    /// Recent Files before anything is typed: the file on the screen, then the list of Recent Files, then the other
    /// tabs. Terminals and commits are no files.
    static func recentPaths(
        shown: String?, recent: [String], tabs: [String], most: Int = SearchRow.mostRecent
    ) -> [String] {
        var seen: Set<PathKey> = []
        let files = ([shown].compactMap { $0 } + recent + tabs).filter { TabKind.isFile($0) && !$0.isEmpty }
        return Array(files.filter { seen.insert(PathKey($0)).inserted }.prefix(most))
    }

    /// The row with what matches in its folder and name, or nil.
    func matching(_ query: String) -> (row: SearchRow, score: Double)? {
        let start = folder.text.isEmpty ? "" : "\(folder.text)/"
        guard let match = FuzzyMatch(query, in: start + name.text) else {
            return nil
        }
        let row = SearchRow(
            path: path, name: MarkedText(name.text, match.indices, offset: start.unicodeScalars.count),
            folder: MarkedText(folder.text, match.indices))
        return (row, match.score)
    }

    /// The rows that match, the best first; of two the same the more recent one.
    static func matching(_ rows: [SearchRow], _ query: String) -> [SearchRow] {
        guard !SettingValues.trimmed(query).isEmpty else {
            return rows
        }
        let found = rows.enumerated().compactMap { index, row in
            row.matching(query).map { (row: $0.row, score: $0.score, index: index) }
        }
        return found.sorted { ($1.score, $0.index) < ($0.score, $1.index) }.map(\.row)
    }
}

/// What was typed, without a line and a column at its end: "cart:42", "cart:42:7". The core reads it the same way, and
/// a ":" without its number yet is left out (`splitLocation`).
struct TypedPlace: Hashable, Sendable {
    let text: String
    /// Both count from 1.
    let line: Int?
    let column: Int?

    /// Further than any text goes.
    private static let last = 1_000_000_000

    init(_ query: String) {
        var rest = Substring(SettingValues.trimmed(query))
        if rest.unicodeScalars.last == ":" {
            rest.unicodeScalars.removeLast()
        }
        var numbers: [Int] = []
        while numbers.count < 2 {
            let digits = rest.unicodeScalars.reversed().prefix { ("0"..."9").contains($0) }
            let before = rest.unicodeScalars.dropLast(digits.count)
            guard !digits.isEmpty, before.last == ":" else {
                break
            }
            let number = Int(String(String.UnicodeScalarView(digits.reversed()))) ?? Self.last
            numbers.insert(min(number, Self.last), at: 0)
            rest = Substring(before.dropLast())
        }
        text = SettingValues.trimmed(String(rest))
        line = numbers.first
        column = numbers.count > 1 ? numbers[1] : nil
    }

    /// Where the caret goes, or nil for the file as it is.
    var place: TextPlace? {
        line.map { TextPlace(line: $0, column: column ?? 1) }
    }
}

/// A line and a column of a text, both counted from 1. One past the end means the end.
public struct TextPlace: Hashable, Sendable {
    public let line: Int
    public let column: Int

    public init(line: Int, column: Int = 1) {
        self.line = max(1, line)
        self.column = max(1, column)
    }
}
