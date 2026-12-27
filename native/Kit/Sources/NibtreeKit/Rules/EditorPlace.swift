/// Where the caret is in an editor and how much is selected, for the status bar.
public struct EditorPlace: Hashable, Sendable {
    /// Both count from 1.
    public var line = 1
    public var column = 1
    /// Units that are selected, and in how many lines; none without a selection.
    public var selected = 0
    public var selectedLines = 0

    public init(line: Int = 1, column: Int = 1, selected: Int = 0, selectedLines: Int = 0) {
        self.line = line
        self.column = column
        self.selected = selected
        self.selectedLines = selectedLines
    }

    /// "Ln 3, Col 2 (8 selected, 3 lines)", as `StatusBar.svelte` says it.
    public var text: String {
        let lines = selectedLines > 1 ? ", \(selectedLines) lines" : ""
        return "Ln \(line), Col \(column)" + (selected > 0 ? " (\(selected) selected\(lines))" : "")
    }
}

extension IndentStyle {
    /// "Spaces: 4".
    public var text: String { "\(usesTabs ? "Tab Size" : "Spaces"): \(size)" }

    public var tooltip: String {
        isDetected
            ? "Indentation detected from the file (Settings > Editor)" : "Indentation (change in Settings > Editor)"
    }
}

/// The carets of an editor in the order of the text, in UTF-16 units.
public struct EditorSelection: Hashable, Sendable {
    public struct Caret: Hashable, Sendable {
        public let anchor: Int
        /// The end that moves; the same as `anchor` without a selection.
        public let head: Int

        public init(anchor: Int, head: Int) {
            self.anchor = anchor
            self.head = head
        }

        public var range: Range<Int> { min(anchor, head)..<max(anchor, head) }
    }

    public let all: [Caret]
    /// The index of the one that macOS and the status bar know.
    public let main: Int

    public init(_ all: [Caret], main: Int = 0) {
        self.all = all
        self.main = main
    }
}
