import NibtreeKit
import NibtreeUI

/// The text of a tab, in the library's code editor, one for all groups that show it. It is made when the file is read
/// and goes with the tab, so Undo is still there after another tab.
@MainActor
final class EditorDocument: EditorText {
    let code: NCodeDocument

    init(_ content: String, in editor: OpenEditor) {
        code = NCodeDocument(content)
        code.onedit = { [weak editor] in editor?.edited() }
    }

    /// For `FilesInEditor`.
    static let make: OpenEditor.MakeText = { content, _, editor in EditorDocument(content, in: editor) }

    var text: String { code.text }
    var length: Int { code.length }
    var lineCount: Int { code.lineCount }

    func start(_ count: Int) -> String { code.start(count) }

    func isSame(as text: String) -> Bool { code.isSame(as: text) }

    func indent(as style: IndentStyle) {
        code.indent = NCodeIndent(size: style.size, tabSize: style.size, usesTabs: style.usesTabs)
    }

    func apply(_ changes: [TextChange], followsEnd: Bool) {
        code.make(changes.map { NCodeDocument.Edit($0.from..<$0.to, $0.insert) }, followsEnd: followsEnd)
    }

    func makePane(at position: TabPosition?, in editor: OpenEditor) -> any EditorPane {
        EditorCodePane(of: self, at: position, in: editor)
    }
}

/// The text view of a tab in one group, with its caret and scroll place.
@MainActor
final class EditorCodePane: EditorPane {
    let code: NCodePane
    private var document: NCodeDocument { code.document }

    init(of document: EditorDocument, at position: TabPosition?, in editor: OpenEditor) {
        code = NCodePane(of: document.code)
        if let position {
            let caret = document.code.place(line: position.line, column: position.column)
            code.selection = caret..<caret
            code.show(top: position.topLine)
        }
        let tell = { [weak self, weak editor] () -> Void in
            if let self {
                editor?.moved(self)
            }
        }
        code.onselect = tell
        code.onscroll = tell
        code.onfocus = { [weak self, weak editor] in
            if let self {
                editor?.focused(self)
            }
        }
        code.onblur = { [weak editor] in editor?.left() }
        code.finder.onnotice = { [weak editor] in editor?.tell($0, $1) }
        code.onkey = { [weak code] event in (code?.window as? MainWindow)?.runEditorKey(event) ?? false }
    }

    var place: EditorPlace {
        let selection = code.selection
        let caret = document.position(of: code.head)
        let ends = (document.position(of: selection.lowerBound), document.position(of: selection.upperBound))
        return EditorPlace(
            line: caret.line + 1, column: caret.column + 1, selected: selection.count,
            selectedLines: selection.isEmpty ? 0 : ends.1.line - ends.0.line + 1)
    }

    var caretLines: Set<Int> { Set(code.caretLines.map { $0 + 1 }) }

    func position(last: TabPosition?) -> TabPosition {
        let caret = document.position(of: code.head)
        let top = code.topLine ?? last?.topLine ?? 0
        return TabPosition(line: caret.line, column: caret.column, topLine: (top * 100).rounded() / 100)
    }

    var selection: EditorSelection {
        let (all, main) = code.carets
        return EditorSelection(all.map { EditorSelection.Caret(anchor: $0.anchor, head: $0.head) }, main: main)
    }

    var selectedText: String { code.selectedText }

    func show(line: Int, column: Int) {
        let caret = document.place(line: line, column: column)
        code.selection = caret..<caret
        code.show(middle: document.position(of: caret).line)
    }

    var isOnScreen: Bool { code.isOnScreen }

    var hasKeyboard: Bool { code.hasKeyboard }

    var hasKeyboardInFind: Bool { code.finder.hasKeyboard }

    func focus() {
        code.takeKeyboard()
    }

    func run(_ command: CommandId) {
        switch command {
        case .editFind: code.finder.open(replaces: false)
        case .editReplace: code.finder.open(replaces: true)
        case .editFindNext: code.finder.next()
        case .editFindPrevious: code.finder.previous()
        case .editSelectAllOccurrences: code.finder.selectAll()
        default:
            if let command = Self.commands[command] {
                code.run(command)
            }
        }
    }

    func show(_ code: SceneCode) {
        code.folds.forEach { self.code.fold(line: $0 - 1) }
        self.code.lineMarks = code.marks.compactMap { mark in
            NCodeMarkKind(rawValue: mark.kind).map { NCodeLineMark(mark.from - 1..<max(mark.from - 1, mark.to), $0) }
        }
        self.code.scroll(rows: code.rows)
    }

    static let commands: [CommandId: NCodeCommand] = [
        .codeLineComment: .lineComment, .codeBlockComment: .blockComment, .codeDuplicate: .duplicate,
        .codeDeleteLine: .deleteLine, .codeJoinLines: .joinLines, .codeMoveLineUp: .moveLineUp,
        .codeMoveLineDown: .moveLineDown, .codeIndent: .indent, .codeUnindent: .unindent,
        .codeToggleCase: .toggleCase, .codeSortLines: .sortLines, .codeSelectNextOccurrence: .nextOccurrence,
        .codeExpand: .expand, .codeCollapse: .collapse, .codeExpandAll: .expandAll, .codeCollapseAll: .collapseAll,
    ]

    func close() {
        code.close()
    }
}

extension MainWindow {
    /// Does a scene's `find`. The fields do not get the keyboard, so neither has a ring.
    public func show(_ find: SceneFind) -> Bool {
        guard let finder = (texts.paneForScene as? EditorCodePane)?.code.finder else {
            return false
        }
        finder.open(replaces: find.replacement != nil)
        finder.options.regex = find.isPattern
        finder.search = find.text
        finder.replacement = find.replacement ?? ""
        return true
    }

    /// Does a scene's `showCode`: false while there is no editor on the screen.
    public func show(_ code: SceneCode) -> Bool {
        guard let pane = texts.paneForScene as? EditorCodePane, pane.isOnScreen else {
            return false
        }
        contentView?.layoutSubtreeIfNeeded()
        pane.show(code)
        return true
    }
}
