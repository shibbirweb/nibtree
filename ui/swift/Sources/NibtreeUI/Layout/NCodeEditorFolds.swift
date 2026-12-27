import AppKit
import NibtreeCode

/// Folding in a live code editor (`foldGutter` of `@codemirror/language`). The text keeps what is hidden, so copying,
/// saving and Undo know nothing of it: only the layout of this view gives those letters no room.
extension NCodeEditorText {
    // MARK: Changing them

    /// Another set of folds; what was at the top stays there.
    private func setFolds(_ next: NCodeFolds) {
        guard next != folds else {
            return
        }
        onhold?()
        let changed = Set(folds.all).symmetricDifference(next.all)
        folds = next
        countRows()
        refolded += changed
        refold()
        // A caret in what is hidden now goes to where that begins.
        if carets.all.contains(where: { folds.hiding($0.head) != nil || folds.hiding($0.anchor) != nil }) {
            let all = carets.all.map { caret in
                NCodeCaret(
                    anchor: folds.over(caret.anchor, isForward: caret.anchor > caret.head),
                    head: folds.over(caret.head, isForward: caret.head > caret.anchor))
            }
            select(NCodeCarets(all, main: carets.mainIndex))
        }
        if let room {
            fill(room)
        }
        onresize?()
        redraw()
        onrelease?([], false)
    }

    private func countRows() {
        setter.folds = folds
        setter.sign = folds.isEmpty ? 0 : NCodeEditorLook.foldSign
        codeRows = folds.isEmpty ? NCodeRows(lineCount: starts.count) : NCodeRows(folds, starts: starts)
    }

    /// The text changed, by these swaps; nil when it is another text.
    func moveFolds(_ swaps: [NCodeSwap]?, isOwn: Bool) {
        finder?.textChanges(by: swaps)
        if let swaps {
            markPlaces.move(by: swaps)
        }
        if !folds.isEmpty {
            let last = folds
            if let swaps {
                if folds.move(by: swaps, opens: isOwn) {
                    // The layout has the new places by the time this is read.
                    refolded += last.all.map { NCodeSwap.moved($0, by: swaps) } + folds.all
                }
            } else {
                folds = NCodeFolds()
            }
        }
        countRows()
    }

    /// Lays out again what was hidden or shows now. Not while the text changes.
    func refold() {
        guard !refolded.isEmpty, let layoutManager else {
            return
        }
        let all = refolded.map { $0.clamped(to: 0..<storage.length) }.filter { !$0.isEmpty }
        refolded = []
        guard let first = all.map(\.lowerBound).min(), let last = all.map(\.upperBound).max() else {
            return
        }
        // Many small pieces take longer than all of it.
        for range in all.count > 20 ? [first..<last] : all {
            let range = NSRange(location: range.lowerBound, length: range.count)
            layoutManager.invalidateGlyphs(forCharacterRange: range, changeInLength: 0, actualCharacterRange: nil)
            layoutManager.processEditing(
                for: storage, edited: .editedAttributes, range: range, changeInLength: 0, invalidatedRange: range)
        }
    }

    /// A range with all of the rows it touches.
    func wholeRows(_ range: NSRange) -> NSRange {
        guard !folds.isEmpty, NSMaxRange(range) <= storage.length else {
            return range
        }
        let first = codeRows.row(ofLine: line(at: range.location))
        let last = codeRows.row(ofLine: line(at: NSMaxRange(range)))
        let (start, end) = (units(ofRow: first).lowerBound, units(ofRow: last).upperBound)
        return NSRange(location: start, length: max(end, NSMaxRange(range)) - start)
    }

    /// Something goes to these places, so they must show.
    func openFolds(at places: [Int]) {
        guard !folds.isEmpty, places.contains(where: { folds.hiding($0) != nil }) else {
            return
        }
        var next = folds
        for place in places {
            _ = next.open(at: place)
        }
        setFolds(next)
    }

    /// A match must show, also when it is all that a fold hides.
    func openFolds(over range: Range<Int>) {
        guard !folds.isEmpty else {
            return
        }
        var next = folds
        _ = next.open { $0.overlaps(range) }
        setFolds(next)
    }

    /// Opens a hidden range, and not the folds in it.
    func open(_ hidden: Range<Int>) {
        guard let outer = folds.all.first(where: { $0.lowerBound == hidden.lowerBound }) else {
            return
        }
        var next = folds
        _ = next.open { $0 == outer }
        setFolds(next)
    }

    // MARK: What a row can do

    /// What is folded in a row, or could be: the arrow beside it.
    enum FoldArrow: Equatable {
        case closed(Range<Int>)
        case open(line: Int)
    }

    /// The folds of a row. One that only ends where the row begins is none of it.
    private func closed(inRow row: Int) -> Range<Int>? {
        let units = units(ofRow: row)
        return folds.isEmpty ? nil : folds.hidden(in: units).first { units.contains($0.lowerBound) }
    }

    /// The arrows of some rows. With `isClosedOnly` only those that always show.
    func foldArrows(ofRows rows: Range<Int>, isClosedOnly: Bool) -> [Int: FoldArrow] {
        guard marks.hasFoldArrows else {
            return [:]
        }
        var arrows: [Int: FoldArrow] = [:]
        if !isClosedOnly {
            // The last line of a row is the one that may go on: `} else {`.
            let lines = rows.map { codeRows.lines(ofRow: $0).upperBound }
            var start = 0
            while start < lines.count {
                var stop = start + 1
                while stop < lines.count, lines[stop] == lines[stop - 1] + 1 {
                    stop += 1
                }
                let run = lines[start]..<lines[stop - 1] + 1
                let source = store.source
                for line in store.folding.foldable(in: run, of: source, language, tabSize: store.indent.tabSize) {
                    arrows[codeRows.row(ofLine: line)] = .open(line: line)
                }
                start = stop
            }
        }
        for row in rows {
            if let fold = closed(inRow: row) {
                arrows[row] = .closed(fold)
            }
        }
        return arrows
    }

    func press(_ arrow: FoldArrow) {
        switch arrow {
        case .closed(let fold): open(fold)
        case .open(let line): close(line: line)
        }
    }

    @discardableResult
    private func close(line: Int) -> Bool {
        let source = store.source
        guard
            let fold = store.folding.fold(ofLine: line, of: source, language, tabSize: store.indent.tabSize),
            !folds.all.contains(fold)
        else {
            return false
        }
        var next = folds
        next.add([fold])
        setFolds(next)
        return true
    }

    // MARK: Commands

    private var caretRows: [Int] {
        var rows: [Int] = []
        for caret in carets.all {
            let row = codeRows.row(ofLine: line(at: min(caret.head, storage.length)))
            if !rows.contains(row) {
                rows.append(row)
            }
        }
        return rows
    }

    /// The first caret whose row can be folded folds it (`foldCode`).
    func foldAtCarets() {
        for row in caretRows where close(line: codeRows.lines(ofRow: row).upperBound) {
            return
        }
    }

    func openAtCarets() {
        var next = folds
        for fold in caretRows.compactMap({ closed(inRow: $0) }) {
            if let outer = folds.all.first(where: { $0.lowerBound == fold.lowerBound }) {
                _ = next.open { $0 == outer }
            }
        }
        setFolds(next)
    }

    func foldAll() {
        var next = folds
        next.add(NCodeFolding.all(in: store.source, language, tabSize: store.indent.tabSize))
        setFolds(next)
    }

    func openAll() {
        setFolds(NCodeFolds())
    }
}
