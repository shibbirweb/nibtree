import AppKit
import NibtreeCode

/// Several carets in a live code editor. macOS types at one selection, which is the main caret here, so its input
/// methods, Services and accessibility stay as they are. The others are kept beside it. What a key does to a caret is
/// still asked of macOS: the selection goes to each of them in turn, and nobody hears of that.
extension NCodeEditorText {
    // MARK: Where they are

    var carets: NCodeCarets {
        let main = NCodeCaret(selection)
        let turned = head == main.anchor ? NCodeCaret(anchor: main.head, head: main.anchor) : main
        return others.isEmpty ? NCodeCarets(turned) : NCodeCarets([turned] + others)
    }

    /// Puts all of them somewhere.
    func select(_ next: NCodeCarets) {
        let next = next.clamped(to: storage.length)
        place(next.main)
        others = next.isSingle ? [] : next.others
        head = next.main.head
        forgetClosed()
        redraw()
        onselect?()
    }

    private func place(_ caret: NCodeCaret) {
        isPlacing = true
        setSelectedRange(NSRange(location: caret.range.lowerBound, length: caret.range.count))
        isPlacing = false
    }

    /// Goes back to the main one. With one, a selection becomes a caret. False when there was nothing to take back.
    func simplify() -> Bool {
        if !others.isEmpty {
            select(NCodeCarets(carets.main))
        } else if !selection.isEmpty {
            select(NCodeCarets(NCodeCaret(head)))
        } else {
            return false
        }
        showCaret()
        return true
    }

    /// Scrolls to the main one.
    func showCaret() {
        scrollRangeToVisible(NSRange(location: min(head, storage.length), length: 0))
    }

    static func moved(_ carets: [NCodeCaret], by swaps: [NCodeSwap]) -> [NCodeCaret] {
        if let changes = NCodeChanges(swaps: swaps) {
            return carets.map { NCodeCaret(anchor: changes.moved($0.anchor), head: changes.moved($0.head)) }
        }
        return carets.map {
            NCodeCaret(anchor: NCodeSwap.moved($0.anchor, by: swaps), head: NCodeSwap.moved($0.head, by: swaps))
        }
    }

    /// macOS changed the text at the main one.
    func moveOthers(_ swaps: [NCodeSwap]) {
        if !others.isEmpty {
            others = Self.moved(others, by: swaps)
        }
    }

    // MARK: Typing

    /// A letter, or the words of an input method. Those are composed at the main caret and go to the others when they
    /// are done, as one step with it.
    override func insertText(_ string: Any, replacementRange: NSRange) {
        // Not while macOS composes, not for a letter that takes the place of another one, as a held key does, and not
        // for a drop.
        let isPlain = replacementRange.location == NSNotFound || replacementRange == selectedRange()
        if isEditable, !hasMarkedText(), isPlain, store.oneStep == nil, let letter = string as? String, typeWithAids(letter) {
            return
        }
        guard !others.isEmpty, isEditable else {
            compose(hasMarkedText() ? .always : nil) {
                super.insertText(string, replacementRange: replacementRange)
            }
            return
        }
        let words = NCodeLines.normalized((string as? NSAttributedString)?.string ?? string as? String ?? "")
        guard hasMarkedText() else {
            let isBefore = replacementRange.location != NSNotFound
            let back = isBefore ? max(0, selection.lowerBound - replacementRange.location) : 0
            make(carets.typed(words, back: back), joining: .soon)
            return
        }
        compose(.always) {
            keepOthers { super.insertText(string, replacementRange: replacementRange) }
        }
        guard !words.isEmpty else {
            return
        }
        let edit = NCodeCarets(others).typed(words)
        let main = Self.moved([carets.main], by: edit.changes.swaps(store.substring))
        store.perform(
            edit.changes.swaps(store.substring), in: self, carets: NCodeCarets(main + edit.carets.all),
            joining: .rest)
    }

    override func setMarkedText(_ string: Any, selectedRange: NSRange, replacementRange: NSRange) {
        compose(hasMarkedText() ? .always : .begins) {
            keepOthers {
                super.setMarkedText(string, selectedRange: selectedRange, replacementRange: replacementRange)
            }
        }
    }

    override func unmarkText() {
        compose(.always) {
            keepOthers { super.unmarkText() }
        }
    }

    /// macOS may say that nothing is composed any more before it changes the text, so it is noted here.
    private func compose(_ joining: NCodeHistory.Joining?, _ work: () -> Void) {
        let last = composing
        composing = joining
        work()
        composing = last
    }

    private func keepOthers(_ work: () -> Void) {
        let last = keepsOthers
        keepsOthers = true
        work()
        keepsOthers = last
    }

    // MARK: Keys

    override func doCommand(by selector: Selector) {
        let name = NSStringFromSelector(selector)
        if name == "cancelOperation:", !hasMarkedText(), simplify() {
            return
        }
        if name == "deleteBackward:", deletePair() {
            return
        }
        if others.isEmpty {
            super.doCommand(by: selector)
        } else if name.hasPrefix("delete") {
            deleteAtAll { super.doCommand(by: selector) }
        } else if name.hasPrefix("move") {
            moveAll(name) { super.doCommand(by: selector) }
        } else {
            super.doCommand(by: selector)
        }
    }

    /// In the space before a line Backspace takes a whole step of it, as on the web.
    override func deleteBackward(_ sender: Any?) {
        guard isEditable, asked == nil, selection.isEmpty, !hasMarkedText(), let step = step(before: head),
            step.count > 1
        else {
            super.deleteBackward(sender)
            return
        }
        let caret = NCodeCarets(NCodeCaret(step.lowerBound))
        make(NCodeEdit(NCodeChanges([NCodeChange(step, "")]), caret), joining: .soon)
    }

    /// The step of indentation before a caret; nil when something else than space is before it.
    private func step(before place: Int) -> Range<Int>? {
        let start = starts[line(at: place)]
        guard place > start, place - start < 200 else {
            return nil
        }
        var units = [UInt16](repeating: 0, count: place - start)
        storage.mutableString.getCharacters(&units, range: NSRange(location: start, length: units.count))
        return store.indent.step(before: units).map { place - $0..<place }
    }

    /// Edit > Delete.
    override func delete(_ sender: Any?) {
        guard !others.isEmpty else {
            super.delete(sender)
            return
        }
        if carets.all.contains(where: { !$0.isEmpty }) {
            deleteAtAll {}
        }
    }

    /// Every selection goes, and at a caret what macOS would take there.
    private func deleteAtAll(_ ask: () -> Void) {
        guard isEditable else {
            return
        }
        let all = carets
        var (changes, next, spot, shift): ([NCodeChange], [NCodeCaret], Int, Int) = ([], [], 0, 0)
        for caret in all.all {
            let change = caret.isEmpty ? deletion(at: caret, ask) : NCodeChange(caret.range, "")
            // Two carets near each other may take the same units.
            let start = max(spot, change.range.lowerBound)
            let range = start..<max(start, change.range.upperBound)
            changes.append(NCodeChange(range, change.text))
            shift += change.text.utf16.count - range.count
            spot = range.upperBound
            next.append(NCodeCaret(range.upperBound + shift))
        }
        place(all.main)
        let edit = NCodeEdit(NCodeChanges(changes), NCodeCarets(next, main: all.mainIndex))
        if !edit.changes.isEmpty {
            make(edit, joining: .soon)
        }
    }

    private func deletion(at caret: NCodeCaret, _ ask: () -> Void) -> NCodeChange {
        place(caret)
        isPlacing = true
        asked = []
        ask()
        let change = asked?.first
        asked = nil
        isPlacing = false
        guard let change, change.text.isEmpty, change.range.upperBound == caret.head,
            let step = step(before: caret.head), step.count > change.range.count, change.range.count == 1
        else {
            return change ?? NCodeChange(at: caret.head, "")
        }
        return NCodeChange(step, "")
    }

    // MARK: Moving

    /// Each goes where macOS would take it. With Shift only the head moves, from where it is.
    private func moveAll(_ name: String, _ move: () -> Void) {
        let extends = name.hasSuffix("AndModifySelection:")
        let all = carets
        let isVertical = ["moveUp", "moveDown"].contains(name.prefix { $0 != ":" && $0 != "A" })
        let columns = columns?.carets == all ? columns?.places ?? [] : []
        var places: [CGFloat] = []
        let next = all.all.enumerated().map { index, caret in
            if isVertical {
                let isDown = name.hasPrefix("moveDown")
                if !caret.isEmpty, !extends {
                    places.append(caretBox(at: isDown ? caret.range.upperBound : caret.range.lowerBound).minX)
                    return NCodeCaret(isDown ? caret.range.upperBound : caret.range.lowerBound)
                }
                places.append(columns.indices.contains(index) ? columns[index] : caretBox(at: caret.head).minX)
                let head = place(from: caret.head, isDown: isDown, column: places[index])
                return NCodeCaret(anchor: extends ? caret.anchor : head, head: head)
            }
            place(extends ? NCodeCaret(caret.head) : caret)
            isPlacing = true
            move()
            isPlacing = false
            let now = selection
            let head = now.lowerBound == caret.head && extends ? now.upperBound : now.lowerBound
            return NCodeCaret(anchor: extends ? caret.anchor : head, head: head)
        }
        let moved = NCodeCarets(next, main: all.mainIndex)
        select(moved)
        self.columns = isVertical && moved.all.count == places.count ? (carets, places) : nil
        showCaret()
    }

    /// The place a row above or below, in the same column.
    private func place(from place: Int, isDown: Bool, column: CGFloat) -> Int {
        let box = caretBox(at: place)
        let y = box.midY + (isDown ? 1 : -1) * NCodeEditorLook.line.height
        if y < textContainerOrigin.y {
            return 0
        }
        layOut(downTo: y)
        if y > lineBox(lineCount - 1).maxY {
            return storage.length
        }
        return characterIndexForInsertion(at: CGPoint(x: column, y: y))
    }
}
