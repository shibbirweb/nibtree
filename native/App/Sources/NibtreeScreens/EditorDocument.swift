import NibtreeKit
import NibtreeUI

/// The text of a tab, in the library's code editor. It is made when the file is read and goes with the tab, so the
/// caret, the view and Undo are still there after another tab.
@MainActor
final class EditorDocument: EditorText {
    let code: NCodeDocument
    private weak var editor: OpenEditor?

    init(_ content: String, at position: TabPosition?, in editor: OpenEditor) {
        code = NCodeDocument(content)
        self.editor = editor
        if let position {
            let caret = code.place(line: position.line, column: position.column)
            code.selection = caret..<caret
            code.show(top: position.topLine)
            editor.moved(to: place)
        }
        code.onedit = { [weak editor] in editor?.edited() }
        code.onselect = { [weak self] in self?.tellPlace() }
        code.onscroll = { [weak editor] in editor?.scrolled() }
        code.onblur = { [weak editor] in editor?.left() }
    }

    /// For `FilesInEditor`.
    static let make: OpenEditor.MakeText = { content, _, position, editor in
        EditorDocument(content, at: position, in: editor)
    }

    // MARK: The text

    var text: String { code.text }
    var length: Int { code.length }

    func start(_ count: Int) -> String { code.start(count) }

    func isSame(as text: String) -> Bool { code.isSame(as: text) }

    var caretLines: Set<Int> { [code.position(of: code.head).line + 1] }

    func indent(as style: IndentStyle) {
        code.indent = NCodeIndent(size: style.size, tabSize: style.size, usesTabs: style.usesTabs)
    }

    // MARK: Changes

    func apply(_ changes: [TextChange]) {
        let selection = code.selection
        let start = TextChange.moved(selection.lowerBound, by: changes)
        let end = max(start, TextChange.moved(selection.upperBound, by: changes))
        code.make(changes.map { NCodeDocument.Edit($0.from..<$0.to, $0.insert) }, selection: start..<end)
        tellPlace()
    }

    func reload(_ change: TextChange) {
        let followsEnd = change.to == code.length && code.isAtEnd
        let top = code.topLine
        // The start of the line at the top, which may be another line then.
        let whole = Int(top ?? 0)
        let place = TextChange.moved(code.place(line: whole, column: 0), by: [change])
        apply([change])
        if followsEnd {
            code.showEnd()
        } else if let top {
            let next = Double(code.position(of: place).line) + top - Double(whole)
            if next != top {
                code.show(top: next)
            }
        }
    }

    // MARK: The place

    func position(last: TabPosition?) -> TabPosition {
        let caret = code.position(of: code.head)
        let top = code.topLine ?? last?.topLine ?? 0
        return TabPosition(line: caret.line, column: caret.column, topLine: (top * 100).rounded() / 100)
    }

    func focus() {
        code.takeKeyboard()
    }

    private var place: EditorPlace {
        let selection = code.selection
        let caret = code.position(of: code.head)
        let lines = selection.isEmpty
            ? 0 : code.position(of: selection.upperBound).line - code.position(of: selection.lowerBound).line + 1
        return EditorPlace(
            line: caret.line + 1, column: caret.column + 1, selected: selection.count, selectedLines: lines)
    }

    private func tellPlace() {
        editor?.moved(to: place)
    }
}
