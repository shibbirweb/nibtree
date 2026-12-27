import AppKit
import NibtreeCode

/// Lays out the lines that a fold joins as one. macOS goes on over ends of lines without a glyph, but takes the first
/// letter behind them for the end of the paragraph: `}` would not be drawn, and the line's own end be a row more.
final class NCodeEditorTypesetter: NSATSTypesetter {
    override func setParagraphGlyphRange(
        _ paragraphRange: NSRange, separatorGlyphRange paragraphSeparatorRange: NSRange
    ) {
        guard let end = lineEnd(from: paragraphSeparatorRange) else {
            super.setParagraphGlyphRange(paragraphRange, separatorGlyphRange: paragraphSeparatorRange)
            return
        }
        let range = NSRange(location: paragraphRange.location, length: end.location - paragraphRange.location)
        super.setParagraphGlyphRange(range, separatorGlyphRange: end)
    }

    /// The first end of a line that shows, as glyphs; nil when the separator is one.
    private func lineEnd(from separator: NSRange) -> NSRange? {
        guard separator.length > 0, let layoutManager,
            let folds = (layoutManager.delegate as? NCodeEditorSetter)?.folds, !folds.isEmpty,
            let text = layoutManager.textStorage?.mutableString
        else {
            return nil
        }
        var place = layoutManager.characterIndexForGlyph(at: separator.location)
        if place < text.length, text.character(at: place) == .newline, folds.covering(place) == nil {
            return nil
        }
        while place < text.length {
            if let fold = folds.covering(place) {
                place = fold.upperBound
                continue
            }
            let stop = folds.next(after: place)?.lowerBound ?? text.length
            let found = text.range(of: "\n", range: NSRange(location: place, length: stop - place))
            if found.location != NSNotFound {
                return NSRange(location: layoutManager.glyphIndexForCharacter(at: found.location), length: 1)
            }
            place = stop
        }
        return NSRange(location: layoutManager.numberOfGlyphs, length: 0)
    }
}
