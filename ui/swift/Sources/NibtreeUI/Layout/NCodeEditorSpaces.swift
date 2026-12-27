import AppKit
import NibtreeCode
import NibtreeTokens

/// Spaces as dots and tabs as arrows, over the letters of a live code editor.
extension NCodeEditorText {
    /// Its sizes are shares of the font's, as in `guideThemes.ts`.
    private enum Look {
        /// Between where the web's dot is full and where it ends.
        static let dot = 0.0575
        /// How far down in the letters' box.
        static let middle = 0.52
        static let (tabLeft, tabRight) = (0.2, 0.25)
        static let (arrowWidth, arrowHeight, arrowLine) = (0.3, 0.6, 0.06)
    }

    func drawSpaces(in rect: CGRect, _ cg: CGContext) {
        let selections = carets.all.filter { !$0.isEmpty }.map(\.range)
        let mode = marks.whitespace
        guard mode != .selection || !selections.isEmpty else {
            return
        }
        let (dots, arrows) = (CGMutablePath(), CGMutablePath())
        var tabs: [CGRect] = []
        var read: (line: Int, runs: [NCodeSpaces], isPlain: Bool)?
        for row in rows(in: rect) where !row.units.isEmpty {
            if read?.line != row.line {
                read = spaces(ofLine: row.line, mode, selections)
            }
            guard let read, !read.runs.isEmpty else {
                continue
            }
            let seen = read.isPlain && row.isAtStart ? seenUnits(of: row, in: rect) : row.units
            for run in read.runs where run.range.overlaps(seen) {
                let part = run.range.clamped(to: seen)
                if run.isTab {
                    add(tabAt: part.lowerBound, in: row, to: &tabs, arrows)
                } else {
                    add(part, in: row, isPlain: read.isPlain && row.isAtStart, seen: rect, to: dots)
                }
            }
        }
        let color = palette.cgColor(.textFaint)
        cg.saveGState()
        cg.setFillColor(color)
        cg.addPath(dots)
        cg.fillPath()
        cg.fill(tabs)
        cg.setStrokeColor(color)
        cg.setLineWidth(Look.arrowLine * NCodeFont.current.size)
        cg.addPath(arrows)
        cg.strokePath()
        cg.restoreGState()
    }

    /// What is drawn of a line, and whether each of its units is one letter wide.
    private func spaces(
        ofLine line: Int, _ mode: NCodeWhitespace, _ selections: [Range<Int>]
    ) -> (line: Int, runs: [NCodeSpaces], isPlain: Bool) {
        let start = starts[line]
        let end = line + 1 < starts.count ? starts[line + 1] - 1 : storage.length
        if mode == .selection, !selections.contains(where: { $0.lowerBound < end && $0.upperBound > start }) {
            return (line, [], true)
        }
        var units = [UInt16](repeating: 0, count: end - start)
        storage.mutableString.getCharacters(&units, range: NSRange(location: start, length: units.count))
        let runs = NCodeSpaces.runs(in: units, mode)
        // In the text, and only what is selected.
        let clipped = NCodeSpaces.clipped(
            runs, from: start, to: mode == .selection ? selections : [start..<max(start, end)])
        return (line, clipped, units.allSatisfy { $0 >= 32 && $0 < 127 })
    }

    /// The units of a row between the left and the right of what is drawn.
    private func seenUnits(of row: Row, in rect: CGRect) -> Range<Int> {
        let advance = NCodePage.advance
        let column = { (x: CGFloat) -> Int in
            Int(min(CGFloat(row.units.count), max(0, (x - NCodeEditorLook.codeLeft) / advance)))
        }
        let (first, last) = (column(rect.minX), column(rect.maxX + advance))
        return row.units.lowerBound + first..<row.units.lowerBound + max(first, last)
    }

    private func place(of unit: Int) -> CGFloat {
        guard let layoutManager else {
            return 0
        }
        let glyph = layoutManager.glyphIndexForCharacter(at: unit)
        return textContainerOrigin.x + layoutManager.location(forGlyphAt: glyph).x
    }

    /// The height of the marks in a row, from the top of the view.
    private func middle(of row: Row) -> CGFloat {
        let font = NTypography.nsFont(NCodeEditorLook.numberFont)
        return row.box.minY + rowLine.baseline - font.ascender.rounded() + Look.middle * NCodeEditorLook.letterHeight
    }

    private func add(_ run: Range<Int>, in row: Row, isPlain: Bool, seen rect: CGRect, to dots: CGMutablePath) {
        let advance = NCodePage.advance
        var (start, step) = (CGFloat.zero, advance)
        if isPlain {
            start = NCodeEditorLook.codeLeft + CGFloat(run.lowerBound - row.units.lowerBound) * advance
        } else {
            // In text from right to left the next space is to the left.
            start = place(of: run.lowerBound)
            step = run.count > 1 ? (place(of: run.upperBound - 1) - start) / CGFloat(run.count - 1) : advance
        }
        let (radius, y) = (Look.dot * NCodeFont.current.size, middle(of: row))
        for index in 0..<run.count {
            let x = start + CGFloat(index) * step + advance / 2
            if x > rect.minX - 1, x < rect.maxX + 1 {
                dots.addEllipse(in: CGRect(x: x - radius, y: y - radius, width: 2 * radius, height: 2 * radius))
            }
        }
    }

    private func add(tabAt unit: Int, in row: Row, to tabs: inout [CGRect], _ arrows: CGMutablePath) {
        let (em, scale, start) = (NCodeFont.current.size, window?.backingScaleFactor ?? 2, place(of: unit))
        let interval = CGFloat(store.indent.tabSize) * NCodePage.advance
        let left = NCodeEditorLook.codeLeft
        let end = left + (((start - left) / interval + 0.001).rounded(.down) + 1) * interval
        let (from, to) = (start + Look.tabLeft * em, end - Look.tabRight * em)
        guard to > from else {
            return
        }
        let y = middle(of: row)
        tabs.append(CGRect(x: from, y: (y * scale).rounded() / scale, width: to - from, height: 1))
        // The path of `.cm-ws-tab::after` in its box of 6 by 12.
        let box = CGRect(
            x: to + 0.5 - Look.arrowWidth * em, y: y - Look.arrowHeight * em / 2, width: Look.arrowWidth * em,
            height: Look.arrowHeight * em)
        arrows.move(to: CGPoint(x: box.minX + box.width / 12, y: box.minY + box.height / 24))
        arrows.addLine(to: CGPoint(x: box.maxX - box.width / 12, y: box.midY))
        arrows.addLine(to: CGPoint(x: box.minX + box.width / 12, y: box.maxY - box.height / 24))
    }
}
