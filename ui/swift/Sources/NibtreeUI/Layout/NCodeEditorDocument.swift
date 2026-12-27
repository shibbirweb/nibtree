import AppKit

/// A text that outlives its editors: its characters, colors and undo are still there when one shows again, as after
/// another tab. Each place that shows it has an `NCodePane` of it, with a caret and a scroll place of its own; what is
/// typed in one shows in all of them. The web sends each edit from one CodeMirror view to the other instead. The text
/// is asked for: `onedit` only says that it is another one. Places count in UTF-16 units, lines from 0.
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

    let store = NCodeEditorStore()

    public init(_ text: String) {
        store.load(text)
        store.onchange = { [weak self] in self?.onedit?() }
    }

    // MARK: The text

    /// A copy of all of it, with "\n" at the end of its lines.
    public var text: String { store.storage.string }

    public var length: Int { store.storage.length }

    public func start(_ count: Int) -> String {
        store.substring(0..<min(max(0, count), length))
    }

    /// Unit by unit, without a copy.
    public func isSame(as text: String) -> Bool {
        text.utf16.count == length && store.storage.mutableString.isEqual(to: text)
    }

    /// Makes edits, which are in the order of the text, as one step to undo. Every caret and scroll place stays on its
    /// text. With `followsEnd` a pane at the end of the text stays at its end.
    public func make(_ edits: [Edit], followsEnd: Bool = false) {
        // From the end, so that the places before stay as they are.
        let swaps = edits.reversed().map { edit in
            NCodeSwap(place: edit.range.lowerBound, old: store.substring(edit.range), new: edit.text)
        }
        store.perform(swaps, in: nil, carets: nil, followsEnd: followsEnd)
    }

    public var indent: NCodeIndent {
        get { store.indent }
        set { store.indent = newValue }
    }

    // MARK: Places

    public var lineCount: Int { store.starts.count }

    /// The line of a place and how far in it is.
    public func position(of place: Int) -> (line: Int, column: Int) {
        let place = min(max(0, place), length)
        let line = store.line(at: place)
        return (line, place - store.starts[line])
    }

    /// The place in a line, or at its end when the line is shorter; the last line for one that is not there.
    public func place(line: Int, column: Int) -> Int {
        let line = min(max(0, line), lineCount - 1)
        let start = store.starts[line]
        let end = line + 1 < lineCount ? store.starts[line + 1] - 1 : length
        return start + min(max(0, column), end - start)
    }
}

/// One place that shows an `NCodeDocument`: a macOS text view that stays while its editor goes and comes back. Whoever
/// made it closes it, and its memory goes then, also while other panes show the document.
@MainActor
public final class NCodePane {
    public let document: NCodeDocument
    /// The caret or the selection moved.
    public var onselect: (() -> Void)?
    public var onscroll: (() -> Void)?
    /// It has the keyboard now, however it got it; or the keyboard went elsewhere.
    public var onfocus: (() -> Void)?
    public var onblur: (() -> Void)?
    private(set) var isClosed = false

    /// Find and replace in it.
    public let finder: NCodeFinder
    let view: NCodeEditorView
    var code: NCodeEditorText { view.text }

    public init(of document: NCodeDocument) {
        self.document = document
        let props = NCodeEditorProps(
            value: "", language: document.store.language, readOnly: false, lineNumbers: true, wrap: false, label: "",
            extensions: [], onedit: nil)
        view = NCodeEditorView(props: props, palette: document.store.palette, store: document.store)
        finder = NCodeFinder(of: view)
        view.text.finder = finder
        view.text.onselect = { [weak self] in self?.onselect?() }
        view.text.onfocus = { [weak self] in self?.onfocus?() }
        view.text.onblur = { [weak self] in self?.onblur?() }
        view.onscroll = { [weak self] in self?.onscroll?() }
    }

    public func close() {
        guard !isClosed else {
            return
        }
        isClosed = true
        (onselect, onscroll, onfocus, onblur) = (nil, nil, nil, nil)
        finder.stop()
        view.removeFromSuperview()
        view.close()
        code.detach()
    }

    // MARK: Places

    public var selectedText: String { view.text.store.substring(selection) }

    /// The selection, or the caret when it is empty.
    public var selection: Range<Int> {
        get { code.selection }
        set { code.select(newValue.clamped(to: 0..<document.length)) }
    }

    /// The end of the selection that moves.
    public var head: Int { min(code.head, document.length) }

    /// The line at the top of the view, also a part of one. Nil when it was never on the screen.
    public var topLine: Double? { view.topLine }

    /// Scrolls until this line is at the top, once the editor has a size.
    public func show(top line: Double) {
        view.wantsMiddle = false
        view.show(top: line)
    }

    /// The same with the line in the middle, as after a jump to it.
    public func show(middle line: Int) {
        view.wantsMiddle = true
        view.show(top: Double(line))
    }

    /// The end of the text is in view.
    public var isAtEnd: Bool { view.isAtEnd }

    public func showEnd() {
        view.showEnd()
    }

    // MARK: The keyboard

    /// It is in a window, a moment after the editor around it shows.
    public var isOnScreen: Bool { view.window != nil }

    public var hasKeyboard: Bool { view.window?.firstResponder === code }

    /// Takes the keyboard, once it is on the screen.
    public func takeKeyboard() {
        view.takeKeyboard()
    }

    /// What Edit > Undo and Redo do while it has the keyboard.
    public func undo() {
        code.undo(nil)
    }

    public func redo() {
        code.redo(nil)
    }
}
