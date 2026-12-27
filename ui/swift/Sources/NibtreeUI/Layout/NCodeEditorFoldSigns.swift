import AppKit
import NibtreeCode
import NibtreeTokens

extension NCodeEditorLook {
    /// The words on the sign of a fold, and its width with the room around it: padding, border and margin.
    nonisolated static let foldWords = "\u{2026}"
    static var foldSign: CGFloat {
        let words = NTextEngine.layout(
            foldWords, font: numberFont, kerning: 0, tabular: false, truncate: false, width: nil)
        return words.width + 2 * (GMEditorFoldTokens.placeholderPaddingX + 1 + GMEditorFoldTokens.placeholderMarginX)
    }
}

/// The signs that stand for what is hidden, and how carets go over them.
extension NCodeEditorText {
    // MARK: Carets and the mouse

    /// Selections that macOS wants to end in what is hidden end behind it or before it, further on the same way.
    func overFolds(_ ranges: [NSValue], from last: NSRange) -> [NSValue] {
        ranges.map { value in
            let range = value.rangeValue
            let (start, end) = (range.location, NSMaxRange(range))
            guard range.location != NSNotFound, folds.hiding(start) != nil || folds.hiding(end) != nil else {
                return value
            }
            let isForward = range.length == 0 || NSMaxRange(last) == end ? start > last.location : false
            let first = folds.over(start, isForward: isForward)
            if range.length == 0 {
                return NSValue(range: NSRange(location: first, length: 0))
            }
            let isShrinking = last.location == start && end < NSMaxRange(last)
            let stop = max(first, folds.over(end, isForward: !isShrinking))
            return NSValue(range: NSRange(location: first, length: stop - first))
        }
    }

    /// Never in what is hidden: before its sign or behind it, whichever is nearer.
    override func characterIndexForInsertion(at point: NSPoint) -> Int {
        let place = super.characterIndexForInsertion(at: point)
        guard !folds.isEmpty, let fold = folds.covering(place) else {
            return place
        }
        return point.x < signBox(of: fold).midX ? fold.lowerBound : fold.upperBound
    }

    /// The fold whose sign is at a point.
    func fold(at point: CGPoint) -> Range<Int>? {
        guard !folds.isEmpty else {
            return nil
        }
        return seenRows(in: CGRect(x: 0, y: point.y, width: 1, height: 0)).lazy
            .flatMap { self.folds.hidden(in: self.units(ofRow: $0)) }
            .first { self.signBox(of: $0).insetBy(dx: GMEditorFoldTokens.placeholderMarginX, dy: 0).contains(point) }
    }

    // MARK: Drawing

    /// The room of a fold's sign, as high as its row.
    func signBox(of fold: Range<Int>) -> CGRect {
        guard let layoutManager else {
            return .zero
        }
        let row = row(at: fold.lowerBound)
        let glyph = layoutManager.glyphIndexForCharacter(at: fold.lowerBound)
        return CGRect(
            x: textContainerOrigin.x + layoutManager.location(forGlyphAt: glyph).x, y: row.minY,
            width: NCodeEditorLook.foldSign, height: rowLine.height)
    }

    func drawFolds(in rect: CGRect, _ cg: CGContext) {
        guard !folds.isEmpty else {
            return
        }
        let (scale, height) = (window?.backingScaleFactor ?? 2, NCodeEditorLook.letterHeight)
        let words = NTextEngine.layout(
            NCodeEditorLook.foldWords, font: NCodeEditorLook.numberFont, kerning: 0, tabular: false, truncate: false,
            width: nil)
        for fold in seenRows(in: rect).flatMap({ folds.hidden(in: units(ofRow: $0)) }) {
            let room = signBox(of: fold)
            let top = room.minY + (room.height - height) / 2 - 1
            let box = CGRect(
                x: room.minX + GMEditorFoldTokens.placeholderMarginX, y: top,
                width: room.width - 2 * GMEditorFoldTokens.placeholderMarginX, height: height + 2
            ).onPixels(scale)
            let radius = GMEditorFoldTokens.placeholderRadius
            let shape = { (box: CGRect, radius: CGFloat) in
                CGPath(roundedRect: box, cornerWidth: radius, cornerHeight: radius, transform: nil)
            }
            cg.setFillColor(Self.share(0.12, of: palette.cgColor(.accent)))
            cg.addPath(shape(box, radius))
            cg.fillPath()
            cg.setStrokeColor(Self.share(0.3, of: palette.cgColor(.accent)))
            cg.setLineWidth(1)
            cg.addPath(shape(box.insetBy(dx: 0.5, dy: 0.5), radius - 0.5))
            cg.strokePath()
            cg.saveGState()
            cg.translateBy(x: box.minX + 1 + GMEditorFoldTokens.placeholderPaddingX, y: room.minY)
            NTextEngine.draw(
                words, line: rowLine, color: palette.cgColor(.textDim), strike: nil, scale: scale, in: cg,
                phase: room.minY)
            cg.restoreGState()
        }
    }
}
