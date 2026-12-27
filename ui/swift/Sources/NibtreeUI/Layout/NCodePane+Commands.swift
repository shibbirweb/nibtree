import AppKit
import NibtreeCode

/// What a menu does in a code editor. In a text that cannot be typed in only `nextOccurrence` and the folds do
/// something.
public enum NCodeCommand: Hashable, Sendable, CaseIterable {
    case lineComment, blockComment, duplicate, deleteLine, joinLines, moveLineUp, moveLineDown, indent, unindent
    case toggleCase, sortLines, nextOccurrence
    case expand, collapse, expandAll, collapseAll
}

extension NCodePane {
    /// Runs it at all carets, as one step to undo.
    public func run(_ command: NCodeCommand) {
        switch command {
        case .expand: code.openAtCarets()
        case .collapse: code.foldAtCarets()
        case .expandAll: code.openAll()
        case .collapseAll: code.foldAll()
        default: edit(command)
        }
    }

    private func edit(_ command: NCodeCommand) {
        let edits = code.edits
        switch command {
        case .lineComment: code.make(edits.commented())
        case .blockComment: code.make(edits.blockCommented())
        case .duplicate: code.make(edits.duplicated())
        case .deleteLine: code.make(edits.deleted())
        case .joinLines: code.make(edits.joined())
        case .moveLineUp: code.make(edits.moved(down: false))
        case .moveLineDown: code.make(edits.moved(down: true))
        case .indent: code.make(edits.indented())
        case .unindent: code.make(edits.outdented())
        case .toggleCase: code.make(edits.caseToggled())
        case .sortLines: code.make(edits.sorted())
        case .nextOccurrence:
            if let next = edits.nextOccurrence() {
                code.select(next.carets)
                code.scrollRangeToVisible(NSRange(location: next.place, length: 0))
            }
        case .expand, .collapse, .expandAll, .collapseAll: break
        }
    }

    /// All carets and selections in the order of the text, and the index of the main one, which `selection` is.
    public var carets: (all: [(anchor: Int, head: Int)], main: Int) {
        let carets = code.carets
        return (carets.all.map { ($0.anchor, $0.head) }, carets.mainIndex)
    }

    /// The lines with a caret, counted from 0.
    public var caretLines: Set<Int> { Set(code.carets.all.map { document.store.line(at: $0.head) }) }

    /// Asked for each key while it has the keyboard, before the editor's own: true when it did something. With it the
    /// editor has no keys of its own for what `NCodeCommand` does, as the app may give those others.
    public var onkey: (@MainActor (NSEvent) -> Bool)? {
        get { code.onkey }
        set { code.onkey = newValue }
    }

    /// Option with a drag selects a rectangle, else as without Option.
    public var selectsColumns: Bool {
        get { code.selectsColumns }
        set { code.selectsColumns = newValue }
    }

    /// What the editor does by itself while somebody types.
    public var aids: NCodeAids {
        get { code.aids }
        set { code.aids = newValue }
    }

    /// Whose signs a comment has, when the text is shown plain though its language is known.
    public var commentLanguage: NCodeLanguage? {
        get { code.commentLanguage }
        set { code.commentLanguage = newValue }
    }

    public var cursor: NCodeCursor {
        get { code.cursor }
        set { code.cursor = newValue }
    }

    /// Ctrl or Cmd with the wheel, or a pinch: how far, negative for larger text, and whether that is in lines. The
    /// text does not scroll then. Without it nothing listens.
    public var onzoom: (@MainActor (_ distance: Double, _ isInLines: Bool) -> Void)? {
        get { code.onzoom }
        set { code.onzoom = newValue }
    }

    /// What it draws around the letters.
    public var marks: NCodeMarks {
        get { code.marks }
        set { code.marks = newValue }
    }

    /// Does what a click on the arrow of a line does. Lines count from 0.
    public func fold(line: Int) {
        let row = code.codeRows.row(ofLine: min(max(0, line), code.lineCount - 1))
        if let arrow = code.foldArrows(ofRows: row..<row + 1, isClosedOnly: false)[row] {
            code.press(arrow)
        }
    }

    /// Scrolls until so many rows and half of the next one are above the view; 0 is the top.
    public func scroll(rows: Int) {
        view.scroll(to: rows == 0 ? 0 : NCodeEditorLook.paddingY + (CGFloat(rows) + 0.5) * code.rowLine.height)
    }

    /// Lines to mark on the strip beside the scroll bar, which `marks` turns on. They stay on their text through edits
    /// until others come.
    public var lineMarks: [NCodeLineMark] {
        get { code.lineMarks }
        set {
            code.markPlaces = NCodeMarkPlaces(newValue, starts: code.starts)
            view.strip?.update()
        }
    }

    public var window: NSWindow? { view.window }

    /// The clipboard of all code editors, for an app that is only tried and must leave the one of macOS alone.
    public static var pasteboard: NSPasteboard {
        get { NCodeEditorText.pasteboard }
        set { NCodeEditorText.pasteboard = newValue }
    }

    /// Whether this is the text of a code editor, not another field.
    public static func isEditor(_ responder: NSResponder?) -> Bool { responder is NCodeEditorText }
}
