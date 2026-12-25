import AppKit
import NibtreeTokens

extension NDiffPaneLook {
    /// The whole pane at rest. SwiftUI put the canvas on whole device pixels; the words keep the fractions WebKit
    /// draws at, and the backgrounds end on whole pixels. The frame has drawn the background already.
    func draw(size: CGSize, palette: Palette, scale: CGFloat, in cg: CGContext) {
        let frame = state.frame
        let left = frame.minX - (frame.minX * scale).rounded() / scale
        let top = frame.minY - (frame.minY * scale).rounded() / scale
        let codeStart = left + (isGutterLast ? 0 : gutter)
        let codeWidth = max(0, frame.width - gutter)
        let visible = rows(from: -top, to: size.height - top)
        let canvas = CGRect(origin: .zero, size: size)
        cg.saveGState()
        // Code that does not fit is cut until the live pane scrolls it.
        cg.clip(to: canvas)
        cg.saveGState()
        cg.clip(to: CGRect(x: codeStart, y: 0, width: codeWidth, height: size.height))
        drawBacks(visible, left: codeStart, width: codeWidth, top: top, palette: palette, scale: scale, in: cg)
        drawCode(visible, left: codeStart, top: top, palette: palette, scale: scale, in: cg)
        cg.restoreGState()
        drawGutter(
            visible, left: isGutterLast ? left + codeWidth : left, top: top, bottom: size.height, palette: palette,
            scale: scale, in: cg)
        cg.restoreGState()
    }

    // MARK: Code

    /// The words of the rows, with the content's top at `top`.
    private func drawCode(
        _ rows: Range<Int>, left: CGFloat, top: CGFloat, palette: Palette, scale: CGFloat, in cg: CGContext
    ) {
        for index in rows {
            let row = pane.rows[index]
            if row.kind == .filler {
                continue
            }
            let baseline = ((top + self.top(index) + line.baseline) * scale).rounded() / scale
            pane.pages[row.text].draw(
                row.line, x: left + Self.codeLeft, baseline: baseline, palette: palette, in: cg)
        }
    }

    /// The colors behind the rows' words, in a column from `left`, `width` wide.
    func drawBacks(
        _ rows: Range<Int>, left: CGFloat, width: CGFloat, top: CGFloat, palette: Palette, scale: CGFloat,
        in cg: CGContext
    ) {
        func snap(_ value: CGFloat) -> CGFloat { (value * scale).rounded() / scale }
        func fill(_ color: GMColorToken, from start: CGFloat, to end: CGFloat, _ box: CGRect) {
            cg.setFillColor(palette.cgColor(color))
            cg.fill(CGRect(x: snap(start), y: box.minY, width: snap(end) - snap(start), height: box.height))
        }

        let textLeft = left + Self.codeLeft
        for index in rows {
            let row = pane.rows[index]
            guard row.kind == .changed || row.kind == .removed else {
                continue
            }
            let y = top + self.top(index)
            let box = CGRect(x: left, y: y, width: width, height: line.height).onPixels(scale)
            let word = wordBox(y: y).onPixels(scale)
            if row.kind == .removed {
                // The block and its lines both have the color, and the block's padding shows it once.
                fill(.diffDeleted, from: left, to: left + width, box)
                fill(.diffDeleted, from: textLeft, to: left + width, box)
                for span in pane.spans(row) {
                    // CodeMirror's own red is no token either.
                    fill(.diffRemovedWord, from: textLeft + span.start, to: textLeft + span.end, word)
                }
                continue
            }
            fill(lineColor, from: left, to: left + width, box)
            if layout == .inline {
                fill(.diffAdded, from: textLeft, to: textLeft + pane.width(of: row), word)
            }
            cg.setFillColor(palette.cgColor(wordColor))
            for span in pane.spans(row) {
                let (start, end) = (snap(textLeft + span.start), snap(textLeft + span.end))
                let radius = min(GMInlineDiffTokens.changeRadius, (end - start) / 2, word.height / 2)
                let part = CGRect(x: start, y: word.minY, width: end - start, height: word.height)
                cg.addPath(CGPath(roundedRect: part, cornerWidth: radius, cornerHeight: radius, transform: nil))
                cg.fillPath()
            }
        }
        if layout == .aligned {
            for filler in pane.fillers where filler.overlaps(rows) {
                let height = CGFloat(filler.count) * line.height
                let box = CGRect(x: snap(left), y: top + self.top(filler.lowerBound), width: width, height: height)
                Self.hatch(box.onPixels(scale), color: palette.cgColor(.borderStrong), in: cg)
            }
        }
    }

    /// The box WebKit fills behind words in a line: the font's own height, not the line's.
    private func wordBox(y: CGFloat) -> CGRect {
        let font = NTypography.nsFont(NCodeEditorLook.numberFont)
        let (ascent, descent) = (font.ascender.rounded(), (-font.descender).rounded())
        return CGRect(x: 0, y: y + line.baseline - ascent, width: 0, height: ascent + descent)
    }

    /// `repeating-linear-gradient(-45deg, ...)`: a stripe every `fillerGap` points, measured from the bottom right
    /// corner. Only the stripes in sight are drawn.
    private static func hatch(_ box: CGRect, color: CGColor, in cg: CGContext) {
        let seen = box.intersection(cg.boundingBoxOfClipPath)
        guard !seen.isNull, seen.width > 0, seen.height > 0 else {
            return
        }
        // Along an edge, a step is longer than across the stripes.
        let slant = CGFloat(2).squareRoot()
        let step = GMDiffFrameTokens.fillerGap * slant
        let middle = GMDiffFrameTokens.fillerStripe / 2 * slant
        let nearest = box.maxX - seen.maxX + box.maxY - seen.maxY
        let farthest = box.maxX - seen.minX + box.maxY - seen.minY
        cg.saveGState()
        cg.clip(to: seen)
        cg.setStrokeColor(color)
        cg.setLineWidth(GMDiffFrameTokens.fillerStripe)
        cg.setLineCap(.butt)
        var distance = max(0, (nearest / step).rounded(.down)) * step + middle
        // Past the edges, so a stripe's own end is never seen.
        let over = step
        while distance < farthest + step {
            let bottom = box.maxX - distance
            cg.move(to: CGPoint(x: bottom - over, y: box.maxY + over))
            cg.addLine(to: CGPoint(x: bottom + box.height + over, y: box.minY - over))
            distance += step
        }
        cg.strokePath()
        cg.restoreGState()
    }

    // MARK: Gutter

    /// The numbers with what is beside them, in a column from `left`. Inline the column goes on to `bottom`; side by
    /// side it ends with the text.
    func drawGutter(
        _ rows: Range<Int>, left: CGFloat, top: CGFloat, bottom: CGFloat, palette: Palette, scale: CGFloat,
        in cg: CGContext
    ) {
        func snap(_ value: CGFloat) -> CGFloat { (value * scale).rounded() / scale }
        func fill(_ color: GMColorToken, _ box: CGRect) {
            cg.setFillColor(palette.cgColor(color))
            cg.fill(box)
        }

        let (start, end) = (snap(left), snap(left + gutter))
        let contentTop = snap(top)
        let contentBottom = layout == .inline ? bottom : snap(top + contentSize.height)
        fill(
            .editorGutter,
            CGRect(x: start, y: contentTop, width: end - start, height: max(0, contentBottom - contentTop)))
        for index in rows {
            let row = pane.rows[index]
            let y = top + self.top(index)
            let box = CGRect(x: start, y: y, width: end - start, height: line.height).onPixels(scale)
            if let color = numberColor(row) {
                fill(color, box)
            }
            if let color = gapColor(row) {
                fill(color, CGRect(x: start, y: box.minY, width: end - start, height: GMMergeViewTokens.gapEdge))
            }
            if let color = barColor(row) {
                let bar = snap(left + numbers + Self.barLeft)
                fill(color, CGRect(x: bar, y: box.minY, width: end - bar, height: box.height))
            }
            if let number = row.number {
                NCodeEditorLook.drawNumber(
                    number, right: left + numbers, top: y, color: palette.cgColor(.editorLineNumber), line: line,
                    scale: scale, in: cg)
            }
            if let sign = sign(row) {
                drawSign(
                    sign.text, left: left + numbers, top: y, color: palette.cgColor(sign.color), scale: scale, in: cg)
            }
        }
    }

    /// A sign in the middle of its column.
    private func drawSign(
        _ sign: String, left: CGFloat, top: CGFloat, color: CGColor, scale: CGFloat, in cg: CGContext
    ) {
        let words = NTextEngine.layout(
            sign, font: NCodeEditorLook.numberFont, kerning: 0, tabular: false, truncate: false, width: nil)
        cg.saveGState()
        cg.translateBy(x: left + (GMDiffFrameTokens.signWidth - words.width) / 2, y: top)
        NTextEngine.draw(words, line: line, color: color, strike: nil, scale: scale, in: cg, phase: top)
        cg.restoreGState()
    }
}
