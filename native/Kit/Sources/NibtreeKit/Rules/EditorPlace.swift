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
