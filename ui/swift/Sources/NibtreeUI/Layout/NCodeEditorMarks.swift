import AppKit
import NibtreeCode
import NibtreeTokens

/// What an editor draws around its letters to show how the code is built. Each is off by itself, and what is off costs
/// nothing.
public struct NCodeMarks: Hashable, Sendable {
    /// Spaces as dots and tabs as arrows.
    public var whitespace = NCodeWhitespace.none
    /// A thin line down each step of indentation.
    public var hasIndentGuides = false
    /// Brackets have a color by how deep they are.
    public var colorsBrackets = false
    /// The margin line is at this column; 0 for none.
    public var rulerColumn = 0
    /// The other places with the text of the selection, or with the word at the caret.
    public var matching: NCodeMatching?
    /// The line of the caret has no background while something is selected, so that the selection shows.
    public var yieldsToSelection = false
    /// The last line can be scrolled up to the top.
    public var scrollsPastEnd = false

    public init() {}
}

/// Draws them, only for the rows in view. The sizes and shares of the colors are those of `guideThemes.ts`.
extension NCodeEditorText {
    func marksChanged(from last: NCodeMarks) {
        if marks.colorsBrackets != last.colorsBrackets {
            let kind = marks.colorsBrackets ? NCodeEditorBracketSetter.self : NCodeEditorSetter.self
            setter = kind.init(line: rowLine, top: NCodeEditorLook.paddingY)
            layoutManager?.delegate = setter
        }
        if marks.scrollsPastEnd != last.scrollsPastEnd, let room {
            fill(room)
        }
        needsDisplay = true
    }

    /// A row in view: one line, or a part of a wrapped one.
    struct Row {
        let line: Int
        /// Without the end of the line.
        let units: Range<Int>
        let box: CGRect
    }

    func rows(in rect: CGRect) -> [Row] {
        let lines = seenLines(in: rect)
        guard wraps, let layoutManager, let textContainer else {
            return lines.map { line in
                Row(line: line, units: units(ofLine: line), box: lineBox(line))
            }
        }
        let room = CGRect(
            x: 0, y: rect.minY - textContainerOrigin.y, width: Self.endless.width, height: max(1, rect.height))
        var rows: [Row] = []
        layoutManager.enumerateLineFragments(
            forGlyphRange: layoutManager.glyphRange(forBoundingRect: room, in: textContainer)
        ) { box, _, _, glyphs, _ in
            let range = layoutManager.characterRange(forGlyphRange: glyphs, actualGlyphRange: nil)
            let line = self.line(at: range.location)
            let units = (range.location..<NSMaxRange(range)).clamped(to: self.units(ofLine: line))
            rows.append(
                Row(
                    line: line, units: units,
                    box: box.offsetBy(dx: self.textContainerOrigin.x, dy: self.textContainerOrigin.y)))
        }
        return rows
    }

    private func units(ofLine line: Int) -> Range<Int> {
        starts[line]..<(line + 1 < starts.count ? starts[line + 1] - 1 : storage.length)
    }

    /// The lines with a row in a part of the view.
    func seenLines(in rect: CGRect) -> Range<Int> {
        let height = rowLine.height
        guard wraps else {
            let line = { (y: CGFloat) -> Int in
                Int(min(CGFloat(self.starts.count - 1), max(0, (y - self.textContainerOrigin.y) / height)))
            }
            return line(rect.minY)..<line(rect.maxY) + 1
        }
        let seen = lines(from: rect.minY, to: rect.maxY)
        guard let first = seen.first, let last = seen.last else {
            return 0..<0
        }
        return first.number - 1..<last.number
    }

    // MARK: Behind the letters

    /// The lines of the carets, unless a selection takes their place.
    func currentLines(in rect: CGRect) -> Set<Int> {
        marks.yieldsToSelection && carets.activePlaces.isEmpty ? [] : activeLines(in: rect)
    }

    /// Over the selection, as the web's marks are backgrounds of the letters.
    func drawMatches(in rect: CGRect, _ cg: CGContext) {
        guard let matching = marks.matching else {
            return
        }
        let rows = rows(in: rect)
        guard let first = rows.first, let last = rows.last else {
            return
        }
        let seen = first.units.lowerBound..<last.units.upperBound
        let found = store.source.matches(of: carets, matching, words: NCodeWords(language), in: seen)
        guard !found.isEmpty else {
            return
        }
        cg.setFillColor(Self.share(0.18, of: palette.cgColor(.accent)))
        let (height, scale) = (NCodeEditorLook.letterHeight, window?.backingScaleFactor ?? 2)
        for row in rows {
            for match in found where match.overlaps(row.units) {
                let part = match.clamped(to: row.units)
                let (start, end) = (caretBox(at: part.lowerBound).minX, edge(after: part.upperBound - 1))
                let top = row.box.minY + (rowLine.height - height) / 2
                let box = CGRect(x: min(start, end), y: top, width: abs(end - start), height: height)
                cg.fill(box.onPixels(scale))
            }
        }
    }

    /// Where the letter at a place ends.
    private func edge(after place: Int) -> CGFloat {
        guard let layoutManager, let textContainer else {
            return 0
        }
        let glyph = layoutManager.glyphIndexForCharacter(at: place)
        return layoutManager.boundingRect(forGlyphRange: NSRange(location: glyph, length: 1), in: textContainer).maxX
            + textContainerOrigin.x
    }

    static func share(_ share: CGFloat, of color: CGColor) -> CGColor {
        color.copy(alpha: color.alpha * share) ?? color
    }

    /// The brackets of the rows that are drawn next.
    func readBrackets(in rect: CGRect) {
        guard let setter = layoutManager?.delegate as? NCodeEditorBracketSetter else {
            return
        }
        // Without a language nothing says which brackets are code.
        guard language != .plain else {
            setter.brackets = []
            return
        }
        setter.brackets = store.depths.brackets(in: seenLines(in: rect), of: store.source, language)
        setter.colors = [.bracket1, .bracket2, .bracket3, .tokInvalid].map {
            NCodeEditorStore.shade(palette.cgColor($0))
        }
    }

    // MARK: Over the letters

    func drawMarks(in rect: CGRect, _ cg: CGContext) {
        if marks.whitespace != .none {
            drawSpaces(in: rect, cg)
        }
        let scale = window?.backingScaleFactor ?? 2
        func line(_ x: CGFloat, _ top: CGFloat, _ bottom: CGFloat) -> CGRect {
            CGRect(x: (x * scale).rounded() / scale, y: top, width: 1, height: bottom - top).onPixels(scale)
        }
        if marks.hasIndentGuides {
            cg.setFillColor(Self.share(0.38, of: palette.cgColor(.textFaint)))
            let step = CGFloat(store.indent.size) * NCodePage.advance
            cg.fill(
                guides(in: rect).map {
                    line(NCodeEditorLook.codeLeft + CGFloat($0.level) * step, CGFloat($0.top), CGFloat($0.bottom))
                })
        }
        if marks.rulerColumn > 0 {
            cg.setFillColor(Self.share(0.45, of: palette.cgColor(.textFaint)))
            let offset = NCodeRuler.offset(column: marks.rulerColumn, advance: Double(NCodePage.advance))
            cg.fill(line(NCodeEditorLook.codeLeft + CGFloat(offset), rect.minY, rect.maxY))
        }
    }

    private func guides(in rect: CGRect) -> [NCodeGuides.Run] {
        let (lines, source, indent) = (seenLines(in: rect), store.source, store.indent)
        let levels = NCodeGuides.levels(of: lines, lineCount: starts.count, step: indent.size) {
            source.leadColumns(ofLine: $0, tabSize: indent.tabSize)
        }
        let height = Double(rowLine.height)
        let blocks = zip(lines, levels).map { line, levels in
            let box = lineBox(line)
            return NCodeGuides.Block(
                top: Double(box.minY), height: Double(box.height), levels: levels,
                isWrapped: Double(box.height) > height * 1.5)
        }
        return NCodeGuides.runs(blocks, rowHeight: height)
    }
}
