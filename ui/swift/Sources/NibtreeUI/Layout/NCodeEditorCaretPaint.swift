import AppKit
import NibtreeCode
import NibtreeTokens

/// Where the carets of a live code editor are, and their views, all of them in one place. They blink together.
extension NCodeEditorText {
    /// The ones that may be seen in a part of the view, with their selections.
    func carets(in rect: CGRect) -> [NCodeCaret] {
        guard !others.isEmpty else {
            return [carets.main]
        }
        let units = units(in: rect)
        return carets.all.filter { $0.range.lowerBound <= units.upperBound && $0.range.upperBound >= units.lowerBound }
    }

    /// The units of the rows in a part of the view, and some more.
    private func units(in rect: CGRect) -> Range<Int> {
        guard !wraps else {
            return 0..<storage.length
        }
        let seen = seenRows(in: rect)
        let first = codeRows.lines(ofRow: seen.lowerBound).lowerBound
        let last = codeRows.lines(ofRow: seen.upperBound - 1).upperBound
        return starts[first]..<(last + 1 < starts.count ? starts[last + 1] : storage.length)
    }

    /// The lines of the carets.
    func activeLines(in rect: CGRect) -> Set<Int> {
        let length = storage.length
        return Set(carets(in: rect).map { line(at: min($0.head, length)) })
    }

    /// The row and the place of a caret, without a width.
    func caretBox(at place: Int) -> CGRect {
        let place = min(place, storage.length)
        guard let layoutManager, let textContainer else {
            return .zero
        }
        layOut(through: line(at: place))
        let (before, after) = folds.isEmpty ? (nil, nil) : (folds.covering(place - 1), folds.covering(place))
        let isAtEnd = place == storage.length || after != nil
            || storage.mutableString.character(at: place) == .newline
        let isAtStart = place == 0 || (before == nil && storage.mutableString.character(at: place - 1) == .newline)
        if isAtStart {
            let box = isAtEnd || !wraps ? lineBox(line(at: place)) : row(at: place)
            return CGRect(x: NCodeEditorLook.codeLeft, y: box.minY, width: 0, height: rowLine.height)
        }
        if let before {
            let box = signBox(of: before)
            return CGRect(x: box.maxX, y: box.minY, width: 0, height: rowLine.height)
        }
        if isAtEnd {
            let glyph = layoutManager.glyphIndexForCharacter(at: place - 1)
            let box = layoutManager.boundingRect(forGlyphRange: NSRange(location: glyph, length: 1), in: textContainer)
            let row = row(at: place - 1)
            return CGRect(x: box.maxX + textContainerOrigin.x, y: row.minY, width: 0, height: row.height)
        }
        let row = row(at: place)
        let glyph = layoutManager.glyphIndexForCharacter(at: place)
        return CGRect(
            x: textContainerOrigin.x + layoutManager.location(forGlyphAt: glyph).x, y: row.minY, width: 0,
            height: row.height)
    }

    /// Only with the keyboard in the window in front, as every caret of macOS.
    private var showsCarets: Bool { window?.isKeyWindow == true && window?.firstResponder === self }

    // MARK: Their views

    /// macOS calls this when the keyboard comes or goes, the window goes to the front or back, and the caret moves.
    override func updateInsertionPointStateAndRestartTimer(_ restartFlag: Bool) {
        // During a change it would lay out the caret's row before those above it, for a caret that nobody sees: all of
        // them are drawn here.
        if storage.editedMask.isEmpty {
            super.updateInsertionPointStateAndRestartTimer(restartFlag)
        }
        restartBlink()
        needsDisplay = true
    }

    /// All of them show for a while, wherever they are now.
    func restartBlink() {
        blinksAnew = true
        needsLayout = true
    }

    /// Not while the text changes or is drawn: a caret's place needs the rows laid out.
    override func layout() {
        super.layout()
        placeCarets()
    }

    /// Puts a view on each caret in view, and keeps those that are left over for later.
    private func placeCarets() {
        var used = 0
        if showsCarets {
            let (seen, letter, scale) = (seenRows(in: visibleRect), NCodePage.advance, window?.backingScaleFactor ?? 2)
            let (color, height) = (palette.cgColor(.editorCursor), NCodeEditorLook.letterHeight)
            for caret in carets(in: visibleRect) {
                let head = min(caret.head, storage.length)
                guard seen.contains(codeRows.row(ofLine: line(at: head))) else {
                    continue
                }
                if used == caretViews.count {
                    let view = NCodeCaretView()
                    caretViews.append(view)
                    addSubview(view)
                }
                let box = caretBox(at: head)
                let top = box.minY + (box.height - height) / 2
                caretViews[used].show(
                    cursor, color: color,
                    in: cursor.frame(x: box.minX, top: top, height: height, letter: letter, scale: scale),
                    isAnew: blinksAnew)
                used += 1
            }
        }
        blinksAnew = false
        for view in caretViews[used...] {
            view.isHidden = true
            view.layer?.removeAllAnimations()
        }
        // One stays, for the caret that nearly every editor has.
        while caretViews.count > max(1, used) {
            caretViews.removeLast().removeFromSuperview()
        }
    }
}
