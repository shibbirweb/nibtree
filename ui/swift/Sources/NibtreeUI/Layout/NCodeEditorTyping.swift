import AppKit
import NibtreeCode

/// What a code editor does by itself while somebody types. Each follows a setting of the app; all are off without it.
public struct NCodeAids: Hashable, Sendable {
    /// Brackets and quotes get their other side.
    public var closesBrackets: Bool
    /// The bracket beside a caret and its other side are marked.
    public var matchesBrackets: Bool
    /// A line takes its right indentation when its first word says it.
    public var indentsOnInput: Bool
    /// Ctrl+Space opens a list of words that fit.
    public var completes: Bool
    /// The list opens by itself after a letter, but not in prose.
    public var completesOnTyping: Bool

    public init(
        closesBrackets: Bool = false, matchesBrackets: Bool = false, indentsOnInput: Bool = false,
        completes: Bool = false, completesOnTyping: Bool = true
    ) {
        self.closesBrackets = closesBrackets
        self.matchesBrackets = matchesBrackets
        self.indentsOnInput = indentsOnInput
        self.completes = completes
        self.completesOnTyping = completesOnTyping
    }
}

extension NCodeEditorStore {
    /// The text as it is now, without a copy.
    var source: NCodeSource {
        let (text, inks) = (storage.mutableString, inks)
        return NCodeSource(
            length: storage.length, starts: starts,
            units: { range in
                var units = [UInt16](repeating: 0, count: range.count)
                text.getCharacters(&units, range: NSRange(location: range.lowerBound, length: range.count))
                return units
            },
            tones: { range in inks[range].map { $0?.tone } })
    }
}

extension NCodeEditorText {
    // MARK: Typing

    /// Types a letter with what the editor does about it. False when that is nothing: then it is only a letter.
    func typeWithAids(_ letter: String) -> Bool {
        let rules = NCodeTypingRules(closesBrackets: aids.closesBrackets, indents: aids.indentsOnInput)
        let typed = store.source.typed(
            letter, at: carets, in: language, indent: store.indent, closed: closed, rules: rules)
        guard let typed else {
            return false
        }
        make(typed.edit, joining: .soon)
        closed += typed.closed
        return true
    }

    /// Backspace between two brackets takes both.
    func deletePair() -> Bool {
        guard aids.closesBrackets, isEditable, asked == nil, !hasMarkedText(),
            let edit = store.source.pairDeleted(at: carets, in: language)
        else {
            return false
        }
        make(edit, joining: .soon)
        return true
    }

    /// The text changed, here or in another view.
    func moveClosed(_ swaps: [NCodeSwap]) {
        if !closed.isEmpty {
            closed = NCodeTyped.moved(closed, by: swaps)
        }
    }

    /// The caret went somewhere: brackets on another line are as if somebody had typed them.
    func forgetClosed() {
        guard !closed.isEmpty else {
            return
        }
        let line = line(at: min(head, storage.length))
        closed = closed.filter { self.line(at: min($0, storage.length)) == line }
    }

    // MARK: Brackets

    /// Behind the letters. Only with the keyboard, as on the web, and not while an input method composes.
    func drawBrackets(in rect: CGRect) {
        guard aids.matchesBrackets, window?.firstResponder === self, !hasMarkedText(),
            let cg = NSGraphicsContext.current?.cgContext
        else {
            return
        }
        let (source, main) = (store.source, carets.main)
        // The other side may be in view while its caret is not.
        let seen = Set(carets(in: visibleRect) + [main]).filter(\.isEmpty)
        for match in Set(seen.map(\.head)).compactMap({ NCodeBrackets.match(at: $0, in: source) }) {
            cg.setFillColor(match.isMatched ? NCodeEditorLook.matchingBracket : NCodeEditorLook.strayBracket)
            for place in [match.place, match.other].compactMap({ $0 }) {
                let box = letterBox(at: place)
                if box.intersects(rect) {
                    cg.fill(box)
                }
            }
        }
    }

    /// The room of one letter, as high as the web's background of it.
    private func letterBox(at place: Int) -> CGRect {
        // From caret to caret: the box macOS gives for one glyph may begin far before it.
        let (start, end, height) = (caretBox(at: place), caretBox(at: place + 1), NCodeEditorLook.letterHeight)
        return CGRect(
            x: start.minX, y: start.midY - height / 2, width: max(0, end.minX - start.minX), height: height
        ).onPixels(window?.backingScaleFactor ?? 2)
    }

    // MARK: Dragging

    /// Selected text dragged to another place: macOS puts it in there and takes it away here, which is one step to
    /// undo.
    override func performDragOperation(_ sender: any NSDraggingInfo) -> Bool {
        store.asOneStep { super.performDragOperation(sender) }
    }

    override func draggingEntered(_ sender: any NSDraggingInfo) -> NSDragOperation {
        operation(super.draggingEntered(sender), of: sender)
    }

    override func draggingUpdated(_ sender: any NSDraggingInfo) -> NSDragOperation {
        operation(super.draggingUpdated(sender), of: sender)
    }

    /// Text from another editor is copied, as on the web. Taking it away there would be a second step to undo.
    private func operation(_ operation: NSDragOperation, of sender: any NSDraggingInfo) -> NSDragOperation {
        let isFromOther = sender.draggingSource is NCodeEditorText && sender.draggingSource as AnyObject? !== self
        return isFromOther && !operation.isEmpty ? .copy : operation
    }
}
