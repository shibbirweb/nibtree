/// A popup that a scene opens, as the current app's tools call it.
public enum ScenePopup: String, Decodable, Sendable {
    case quickOpen, fileSearch, recentFiles
    /// Search Everywhere on its tabs Symbols and Text, the last one with its Replace field.
    case goToSymbol, findInFiles, replaceInFiles
    case navigationBar
}

extension WindowPopups {
    /// Does a scene's `openPopup`: false while the window has none yet.
    public func open(_ popup: ScenePopup, typing text: String) -> Bool {
        if current == nil {
            switch popup {
            case .quickOpen: openQuickOpen()
            case .fileSearch: openSearch()
            case .recentFiles: openRecentFiles()
            case .goToSymbol: openSearch(.symbols)
            case .findInFiles: openSearch(.text)
            case .replaceInFiles: openSearch(.text, isReplaceOpen: true)
            case .navigationBar: return false
            }
        }
        switch current {
        case .quickOpen(let popup)?: popup.typed = text
        case .searchEverywhere(let popup)?: popup.query = text
        case .recentFiles(let popup)?: popup.query = text
        case nil: return false
        }
        return true
    }

    /// What a picture still waits for, in words, or nil.
    public var unfinished: String? {
        if case .searchEverywhere(let popup)? = current, popup.isBusy { "the search: \(popup.status)" } else { nil }
    }

    /// The names of the files it shows and the places of the symbols, to find a scene's `waitFor`.
    public var shownWords: [String] {
        switch current {
        case .quickOpen(let popup)?:
            return popup.list.entries.compactMap { entry in
                switch entry.row {
                case .file(let file): file.name.text
                case .symbol(let symbol): symbol.location
                case .outline(let symbol): symbol.name.text
                case .command, .line, .help: nil
                }
            }
        case .searchEverywhere(let popup)?:
            return popup.rows.compactMap { row in
                switch row {
                case .file(let file, _): file.name.text
                case .symbol(let symbol, _): symbol.location
                case .textFile(let file): file.name
                case .header, .more, .textLine: nil
                }
            }
        case .recentFiles(let popup)?: return popup.rows.map(\.name.text)
        case nil: return []
        }
    }
}

/// The find bar of a scene's editor.
public struct SceneFind: Hashable, Decodable, Sendable {
    public let text: String
    public let isPattern: Bool
    /// Left out, the bar has no Replace row.
    public let replacement: String?

    public init(_ text: String, isPattern: Bool = false, replacement: String? = nil) {
        self.text = text
        self.isPattern = isPattern
        self.replacement = replacement
    }

    private enum Key: String, CodingKey {
        case text, regex, replacement
    }

    public init(from decoder: any Decoder) throws {
        let values = try decoder.container(keyedBy: Key.self)
        text = try values.decode(String.self, forKey: .text)
        isPattern = try values.decodeIfPresent(Bool.self, forKey: .regex) ?? false
        replacement = try values.decodeIfPresent(String.self, forKey: .replacement)
    }
}

/// How the editor of a scene shows its text.
public struct SceneCode: Hashable, Decodable, Sendable {
    /// Marked lines, counted from 1; `to` is the last one.
    public struct Mark: Hashable, Decodable, Sendable {
        public let from: Int
        public let to: Int
        public let kind: String

        public init(from: Int, to: Int, kind: String) {
            self.from = from
            self.to = to
            self.kind = kind
        }
    }

    /// The lines whose arrow is pressed, one after the other, counted from 1.
    public let folds: [Int]
    /// How many rows are above the view then.
    public let rows: Int
    /// Made-up ones, for this app only: the current one shows those of git.
    public let marks: [Mark]

    public init(folds: [Int] = [], rows: Int = 0, marks: [Mark] = []) {
        self.folds = folds
        self.rows = rows
        self.marks = marks
    }

    private enum Key: String, CodingKey {
        case folds, rows, marks
    }

    public init(from decoder: any Decoder) throws {
        let values = try decoder.container(keyedBy: Key.self)
        folds = try values.decodeIfPresent([Int].self, forKey: .folds) ?? []
        rows = try values.decodeIfPresent(Int.self, forKey: .rows) ?? 0
        marks = try values.decodeIfPresent([Mark].self, forKey: .marks) ?? []
    }
}
