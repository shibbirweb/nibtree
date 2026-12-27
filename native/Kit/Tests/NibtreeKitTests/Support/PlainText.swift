@testable import NibtreeKit

/// Stands in for the text of an editor: a text with what Undo gives back, and a view for each group.
@MainActor
final class PlainText: EditorText {
    /// The one view of a window that has the keyboard.
    final class Keyboard {
        weak var holder: PlainPane?
    }

    private(set) var text: String
    private(set) var panes: [PlainPane] = []
    private var before: [String] = []
    private weak var editor: OpenEditor?
    fileprivate let keyboard: Keyboard

    init(_ text: String, _ editor: OpenEditor, _ keyboard: Keyboard) {
        self.text = text
        self.editor = editor
        self.keyboard = keyboard
    }

    /// For the texts of one window.
    static var make: OpenEditor.MakeText {
        let keyboard = Keyboard()
        return { content, _, editor in PlainText(content, editor, keyboard) }
    }

    /// Of the only view, or the first one.
    var caret: Int {
        get { panes.first?.caret ?? 0 }
        set { panes.first?.caret = newValue }
    }
    var topLine: Double? {
        get { panes.first?.topLine }
        set { panes.first?.topLine = newValue }
    }
    var focused: Int { panes.map(\.focused).reduce(0, +) }

    var length: Int { text.utf16.count }

    var lineCount: Int { text.utf16.filter { $0 == UInt16(ascii: "\n") }.count + 1 }

    func start(_ count: Int) -> String { String(decoding: Array(text.utf16.prefix(count)), as: UTF16.self) }

    func isSame(as text: String) -> Bool { EditorLines.isSame(self.text, text) }

    func apply(_ changes: [TextChange], followsEnd: Bool) {
        before.append(text)
        for pane in panes {
            pane.caret = TextChange.moved(pane.caret, by: changes)
        }
        text = TextChange.applied(changes, to: text)
        editor?.edited()
    }

    /// Someone types at the end.
    func type(_ words: String) {
        apply([TextChange(from: length, to: length, insert: words)])
        caret = length
    }

    func undo() {
        if let last = before.popLast() {
            text = last
            editor?.edited()
        }
    }

    func indent(as style: IndentStyle) {}

    func keyboardGoesAway() {
        keyboard.holder = nil
    }

    func makePane(at position: TabPosition?, in editor: OpenEditor) -> any EditorPane {
        let pane = PlainPane(of: self, at: position, in: editor)
        panes.append(pane)
        return pane
    }

    fileprivate func close(_ pane: PlainPane) {
        panes.removeAll { $0 === pane }
    }
}

@MainActor
final class PlainPane: EditorPane {
    private let text: PlainText
    private weak var editor: OpenEditor?
    var caret = 0
    var topLine: Double?
    private(set) var focused = 0

    fileprivate init(of text: PlainText, at position: TabPosition?, in editor: OpenEditor) {
        self.text = text
        self.editor = editor
        topLine = position?.topLine
        if let position {
            let lines = text.text.split(separator: "\n", omittingEmptySubsequences: false).map(\.utf16.count)
            caret = lines.prefix(position.line).reduce(0) { $0 + $1 + 1 } + position.column
        }
    }

    private var before: [UInt16] { Array(text.text.utf16.prefix(caret)) }

    var place: EditorPlace {
        let before = before
        let newline = UInt16(ascii: "\n")
        let start = before.lastIndex(of: newline).map { $0 + 1 } ?? 0
        return EditorPlace(line: before.filter { $0 == newline }.count + 1, column: before.count - start + 1)
    }

    func position(last: TabPosition?) -> TabPosition {
        TabPosition(line: place.line - 1, column: place.column - 1, topLine: topLine ?? last?.topLine ?? 0)
    }

    var selection: EditorSelection { EditorSelection([EditorSelection.Caret(anchor: caret, head: caret)]) }

    var selectedText = ""

    func show(line: Int, column: Int) {
        let lines = text.text.split(separator: "\n", omittingEmptySubsequences: false).map(\.utf16.count)
        let line = min(line, lines.count - 1)
        caret = lines.prefix(line).reduce(0) { $0 + $1 + 1 } + min(column, lines[line])
        topLine = Double(line)
        editor?.moved(self)
    }

    var caretLines: Set<Int> { [place.line] }

    /// What it was told to run.
    private(set) var ran: [CommandId] = []

    func run(_ command: CommandId) {
        ran.append(command)
    }

    var isOnScreen: Bool { true }

    var hasKeyboard: Bool { text.keyboard.holder === self }

    var hasKeyboardInFind = false

    func focus() {
        focused += 1
        text.keyboard.holder = self
        editor?.focused(self)
    }

    func close() {
        if hasKeyboard {
            text.keyboard.holder = nil
        }
        text.close(self)
    }
}
