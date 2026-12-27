import AppKit
import NibtreeCode

/// Undo, and a text that another view changes.
extension NCodeEditorText {
    // MARK: Undo

    /// Edit > Undo and Redo send these to whatever has the keyboard.
    @objc func undo(_ sender: Any?) {
        if isEditable, !hasMarkedText() {
            store.undo(in: self)
        }
    }

    @objc func redo(_ sender: Any?) {
        if isEditable, !hasMarkedText() {
            store.redo(in: self)
        }
    }

    // MARK: Another view changes the text

    var selection: Range<Int> {
        let range = selectedRange()
        return range.location..<NSMaxRange(range)
    }

    func select(_ range: Range<Int>) {
        select(NCodeCarets(NCodeCaret(range)))
    }

    /// Notes where it is, before the text changes.
    func hold() {
        held = carets
        onhold?()
    }

    /// Goes there again. macOS moved the selection on its own by now, without a word.
    func letGo(_ swaps: [NCodeSwap], followsEnd: Bool) {
        guard let held else {
            return
        }
        self.held = nil
        guard !swaps.isEmpty else {
            return
        }
        select(NCodeCarets(Self.moved(held.all, by: swaps), main: held.mainIndex))
        onrelease?(swaps, followsEnd)
    }
}
