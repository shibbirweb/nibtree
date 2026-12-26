import AppKit

/// The text of an `NCodeEditor` that outlives it: its caret, scroll place, colors and undo are still there when the
/// editor shows again, as after another tab. The web keeps a CodeMirror view for that; here it is the macOS text view.
/// One editor shows it at a time. The text is asked for: `onedit` only says that it is another one. Places count in
/// UTF-16 units, lines from 0.
@MainActor
public final class NCodeDocument {
    /// One change: the units in `range` give way to `text`.
    public struct Edit: Hashable, Sendable {
        public let range: Range<Int>
        public let text: String

        public init(_ range: Range<Int>, _ text: String) {
            self.range = range
            self.text = text
        }
    }

    /// The text is another one, by a key, Undo or `make`.
    public var onedit: (() -> Void)?
    /// The caret or the selection moved.
    public var onselect: (() -> Void)?
    public var onscroll: (() -> Void)?
    /// The keyboard went elsewhere.
    public var onblur: (() -> Void)?

    let view: NCodeEditorView
    private var code: NCodeEditorText { view.text }

    public init(_ text: String) {
        let props = NCodeEditorProps(
            value: "", language: .plain, readOnly: false, lineNumbers: true, wrap: false, label: "", extensions: [],
            onedit: nil)
        view = NCodeEditorView(props: props, palette: .light, text: text)
        view.text.onchange = { [weak self] in self?.onedit?() }
        view.text.onselect = { [weak self] in self?.onselect?() }
        view.text.onblur = { [weak self] in self?.onblur?() }
        view.onscroll = { [weak self] in self?.onscroll?() }
    }

    // MARK: The text

    /// A copy of all of it, with "\n" at the end of its lines.
    public var text: String { code.string }

    public var length: Int { code.storage.length }

    public func start(_ count: Int) -> String {
        code.storage.mutableString.substring(to: min(max(0, count), length))
    }

    /// Unit by unit, without a copy.
    public func isSame(as text: String) -> Bool {
        text.utf16.count == length && code.storage.mutableString.isEqual(to: text)
    }

    /// Makes edits, which are in the order of the text, as one step to undo, and selects `selection` then.
    public func make(_ edits: [Edit], selection: Range<Int>) {
        code.make(edits, selection: NSRange(location: selection.lowerBound, length: selection.count))
    }

    public var indent: NCodeIndent {
        get { code.indent }
        set { code.indent = newValue }
    }

    // MARK: Places

    /// The selection, or the caret when it is empty.
    public var selection: Range<Int> {
        get {
            let range = code.selectedRange()
            return range.location..<NSMaxRange(range)
        }
        set {
            let range = newValue.clamped(to: 0..<length)
            code.setSelectedRange(NSRange(location: range.lowerBound, length: range.count))
        }
    }

    /// The end of the selection that moves.
    public var head: Int { min(code.head, length) }

    public var lineCount: Int { code.lineCount }

    /// The line of a place and how far in it is.
    public func position(of place: Int) -> (line: Int, column: Int) {
        let line = code.line(at: min(max(0, place), length))
        return (line, min(max(0, place), length) - code.starts[line])
    }

    /// The place in a line, or at its end when the line is shorter; the last line for one that is not there.
    public func place(line: Int, column: Int) -> Int {
        let line = min(max(0, line), lineCount - 1)
        let start = code.starts[line]
        let end = line + 1 < lineCount ? code.starts[line + 1] - 1 : length
        return start + min(max(0, column), end - start)
    }

    /// The line at the top of the view, also a part of one. Nil when it was never on the screen.
    public var topLine: Double? { view.topLine }

    /// Scrolls until this line is at the top, once the editor has a size.
    public func show(top line: Double) {
        view.show(top: line)
    }

    /// The end of the text is in view.
    public var isAtEnd: Bool { view.isAtEnd }

    public func showEnd() {
        view.showEnd()
    }

    /// Takes the keyboard, once it is on the screen.
    public func takeKeyboard() {
        view.takeKeyboard()
    }
}
