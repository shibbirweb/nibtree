@testable import NibtreeKit

/// Stands in for the text view: a text with a caret and what Undo gives back.
@MainActor
final class PlainText: EditorText {
    private(set) var text: String
    var caret = 0
    var topLine: Double?
    private(set) var focused = 0
    private var before: [String] = []
    private weak var editor: OpenEditor?

    init(_ text: String, _ position: TabPosition?, _ editor: OpenEditor) {
        self.text = text
        self.editor = editor
        topLine = position?.topLine
    }

    static let make: OpenEditor.MakeText = { content, _, position, editor in PlainText(content, position, editor) }

    var length: Int { text.utf16.count }

    func start(_ count: Int) -> String { String(decoding: Array(text.utf16.prefix(count)), as: UTF16.self) }

    func isSame(as text: String) -> Bool { EditorLines.isSame(self.text, text) }

    var caretLines: Set<Int> {
        [text.utf16.prefix(caret).filter { $0 == UInt16(ascii: "\n") }.count + 1]
    }

    func apply(_ changes: [TextChange]) {
        before.append(text)
        caret = TextChange.moved(caret, by: changes)
        text = TextChange.applied(changes, to: text)
        editor?.edited()
    }

    func reload(_ change: TextChange) {
        apply([change])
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

    func position(last: TabPosition?) -> TabPosition {
        TabPosition(line: caretLines.first.map { $0 - 1 } ?? 0, column: 0, topLine: topLine ?? last?.topLine ?? 0)
    }

    func indent(as style: IndentStyle) {}

    func focus() {
        focused += 1
    }
}
