import AppKit

/// Words from the keyboard and from input methods, which see the document as one string.
extension NRichSurface: @preconcurrency NSTextInputClient {
    private func spots(_ range: NSRange) -> NRichSelection {
        NRichSelection(
            anchor: model.draft.spot(range.location), head: model.draft.spot(range.location + range.length))
    }

    private func range(_ selection: NRichSelection) -> NSRange {
        let start = model.draft.index(selection.low)
        return NSRange(location: start, length: model.draft.index(selection.high) - start)
    }

    private static func words(_ string: Any) -> String {
        (string as? NSAttributedString)?.string ?? string as? String ?? ""
    }

    func insertText(_ string: Any, replacementRange: NSRange) {
        let words = Self.words(string)
        let composed = model.marked
        model.marked = nil
        goal = nil
        let isPlain = composed == nil && replacementRange.location == NSNotFound
        let target = replacementRange.location != NSNotFound ? spots(replacementRange) : composed
        model.edit(isPlain ? .typing : .other) { draft in
            if let target {
                draft.selection = target
            }
            draft.type(words)
        }
        // On its own, so an undo brings back what was typed.
        var ruled = model.draft
        if ruled.applyRules(after: words) {
            model.edit { $0 = ruled }
        }
    }

    func setMarkedText(_ string: Any, selectedRange: NSRange, replacementRange: NSRange) {
        let words = Self.words(string)
        let target = replacementRange.location != NSNotFound ? spots(replacementRange) : model.marked
        var marked: NRichSelection?
        model.edit(.typing) { draft in
            if let target {
                draft.selection = target
            }
            let start = draft.selection.low
            draft.type(words)
            let end = draft.caret
            // Words over several blocks leave the caret in the first.
            let from = NRichSpot(block: end.block, offset: max(0, end.offset - words.utf16.count))
            marked = words.isEmpty ? nil : NRichSelection(anchor: from, head: end)
            let caret = words.isEmpty ? start : NRichSpot(
                block: from.block, offset: from.offset + min(selectedRange.location, words.utf16.count))
            draft.selection = NRichSelection(draft.clamped(caret))
        }
        model.marked = marked
        needsDisplay = true
    }

    func unmarkText() {
        model.marked = nil
        needsDisplay = true
    }

    /// The words being composed stay as they are.
    func endComposing() {
        if model.marked != nil {
            unmarkText()
            inputContext?.discardMarkedText()
        }
    }

    func selectedRange() -> NSRange { range(model.draft.selection) }

    func markedRange() -> NSRange { model.marked.map { range($0) } ?? NSRange(location: NSNotFound, length: 0) }

    func hasMarkedText() -> Bool { model.marked != nil }

    func attributedSubstring(forProposedRange range: NSRange, actualRange: NSRangePointer?) -> NSAttributedString? {
        let words = model.draft.words as NSString
        let all = NSIntersectionRange(range, NSRange(location: 0, length: words.length))
        actualRange?.pointee = all
        return all.length == 0 ? nil : NSAttributedString(string: words.substring(with: all))
    }

    func validAttributesForMarkedText() -> [NSAttributedString.Key] { [] }

    func firstRect(forCharacterRange range: NSRange, actualRange: NSRangePointer?) -> NSRect {
        actualRange?.pointee = range
        guard let window, let caret = model.geometry?.caret(model.draft.spot(range.location)) else {
            return .zero
        }
        return window.convertToScreen(convert(caret, to: nil))
    }

    func characterIndex(for point: NSPoint) -> Int {
        guard let window else {
            return NSNotFound
        }
        let spot = convert(window.convertPoint(fromScreen: point), from: nil)
        return model.geometry?.spot(at: spot).map { model.draft.index($0) } ?? NSNotFound
    }
}

/// What VoiceOver reads and selects.
extension NRichSurface {
    override func accessibilityValue() -> Any? { model.draft.words }

    override func accessibilityNumberOfCharacters() -> Int { model.draft.words.utf16.count }

    override func accessibilitySelectedText() -> String? {
        attributedSubstring(forProposedRange: selectedRange(), actualRange: nil)?.string ?? ""
    }

    override func accessibilitySelectedTextRange() -> NSRange { selectedRange() }

    override func setAccessibilitySelectedTextRange(_ range: NSRange) {
        model.select(
            NRichSelection(
                anchor: model.draft.spot(range.location), head: model.draft.spot(range.location + range.length)))
    }

    override func accessibilityString(for range: NSRange) -> String? {
        attributedSubstring(forProposedRange: range, actualRange: nil)?.string
    }
}
