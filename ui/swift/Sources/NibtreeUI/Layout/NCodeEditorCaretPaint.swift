import AppKit
import NibtreeCode
import NibtreeTokens

/// Draws the carets of a live code editor, all of them in one place. They blink together.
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
        let height = NCodeEditorLook.line.height
        let line = { (y: CGFloat) -> Int in
            Int(min(CGFloat(self.starts.count - 1), max(0, (y - self.textContainerOrigin.y) / height)))
        }
        let (first, last) = (line(rect.minY), line(rect.maxY))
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
        let isAtEnd = place == storage.length || storage.mutableString.character(at: place) == .newline
        let isAtStart = place == 0 || storage.mutableString.character(at: place - 1) == .newline
        if isAtStart {
            let box = isAtEnd || !wraps ? lineBox(line(at: place)) : row(at: place)
            return CGRect(x: NCodeEditorLook.codeLeft, y: box.minY, width: 0, height: NCodeEditorLook.line.height)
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

    func drawCarets(in rect: CGRect) {
        guard showsCarets, !isBlinkedOut, let cg = NSGraphicsContext.current?.cgContext else {
            return
        }
        cg.setFillColor(palette.cgColor(.editorCursor))
        for caret in carets(in: rect) {
            cg.fill(caretRect(caret))
        }
    }

    private func caretRect(_ caret: NCodeCaret) -> CGRect {
        let (box, width) = (caretBox(at: caret.head), NCodeEditorLook.caretWidth)
        let scale = window?.backingScaleFactor ?? 2
        let left = ((box.minX - width / 2) * scale).rounded() / scale
        return CGRect(x: left, y: box.minY, width: width, height: box.height).onPixels(scale)
    }

    // MARK: Blinking

    /// macOS calls this when the keyboard comes or goes, the window goes to the front or back, and the caret moves.
    override func updateInsertionPointStateAndRestartTimer(_ restartFlag: Bool) {
        super.updateInsertionPointStateAndRestartTimer(restartFlag)
        restartBlink()
        needsDisplay = true
    }

    /// All of them show for a while.
    func restartBlink() {
        blink?.invalidate()
        blink = nil
        isBlinkedOut = false
        blinkLater()
    }

    /// Each turn asks for the next one, so nothing goes on without the editor or while its carets do not show.
    private func blinkLater() {
        guard showsCarets else {
            return
        }
        let timer = Timer(timeInterval: NCodeEditorLook.blink, repeats: false) { [weak self] _ in
            MainActor.assumeIsolated { self?.turnCarets() }
        }
        RunLoop.main.add(timer, forMode: .common)
        blink = timer
    }

    private func turnCarets() {
        isBlinkedOut.toggle()
        for caret in carets(in: visibleRect) {
            setNeedsDisplay(caretRect(caret).insetBy(dx: -1, dy: -1))
        }
        blinkLater()
    }
}
