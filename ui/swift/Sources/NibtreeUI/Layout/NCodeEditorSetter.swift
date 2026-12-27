import AppKit
import NibtreeCode

/// Puts a live editor's rows where WebKit has them: each as high as the web's line box, its baseline on a whole device
/// pixel, and breaking where `NCodeWrap` does.
class NCodeEditorSetter: NSObject, NSLayoutManagerDelegate {
    var line: NLineBox
    /// The room above the first row.
    let top: CGFloat
    /// What is hidden: it has no letters, only the room of the sign that stands for it.
    var folds = NCodeFolds()
    /// How wide that sign is.
    var sign: CGFloat = 0

    required init(line: NLineBox, top: CGFloat) {
        self.line = line
        self.top = top
    }

    func layoutManager(
        _ layoutManager: NSLayoutManager, shouldSetLineFragmentRect lineFragmentRect: UnsafeMutablePointer<NSRect>,
        lineFragmentUsedRect: UnsafeMutablePointer<NSRect>, baselineOffset: UnsafeMutablePointer<CGFloat>,
        in textContainer: NSTextContainer, forGlyphRange glyphRange: NSRange
    ) -> Bool {
        lineFragmentRect.pointee.size.height = line.height
        lineFragmentUsedRect.pointee.size.height = line.height
        let start = top + lineFragmentRect.pointee.minY
        // Half points, for the 2x screens Macs have; on a 1x screen AppKit rounds the rest.
        baselineOffset.pointee = ((start + line.baseline) * 2).rounded() / 2 - start
        return true
    }

    func layoutManager(
        _ layoutManager: NSLayoutManager, shouldBreakLineByWordBeforeCharacterAt charIndex: Int
    ) -> Bool {
        guard folds.isEmpty || folds.hiding(charIndex) == nil else {
            return false
        }
        guard charIndex > 0, let text = layoutManager.textStorage?.mutableString, charIndex < text.length else {
            return true
        }
        let start = max(0, charIndex - 2)
        let units = (start...charIndex).map { text.character(at: $0) }
        return NCodeWrap.breaks(units, before: charIndex - start)
    }

    // MARK: Folds

    /// Hidden units get no glyph, so also the ends of their lines end nothing. The first one keeps the room of the
    /// sign.
    func layoutManager(
        _ layoutManager: NSLayoutManager, shouldGenerateGlyphs glyphs: UnsafePointer<CGGlyph>,
        properties: UnsafePointer<NSLayoutManager.GlyphProperty>, characterIndexes: UnsafePointer<Int>,
        font: NSFont, forGlyphRange glyphRange: NSRange
    ) -> Int {
        let count = glyphRange.length
        guard !folds.isEmpty, count > 0 else {
            return 0
        }
        let hidden = folds.hidden(in: characterIndexes[0]..<characterIndexes[count - 1] + 1)
        guard !hidden.isEmpty else {
            return 0
        }
        var own = Array(UnsafeBufferPointer(start: properties, count: count))
        var fold = hidden.startIndex
        for index in 0..<count {
            let unit = characterIndexes[index]
            while fold < hidden.endIndex, hidden[fold].upperBound <= unit {
                fold += 1
            }
            guard fold < hidden.endIndex else {
                break
            }
            if hidden[fold].lowerBound <= unit {
                own[index] = hidden[fold].lowerBound == unit ? .controlCharacter : .null
            }
        }
        layoutManager.setGlyphs(
            glyphs, properties: own, characterIndexes: characterIndexes, font: font, forGlyphRange: glyphRange)
        return count
    }

    private func isSign(_ unit: Int) -> Bool { folds.covering(unit)?.lowerBound == unit }

    func layoutManager(
        _ layoutManager: NSLayoutManager, shouldUse action: NSLayoutManager.ControlCharacterAction,
        forControlCharacterAt charIndex: Int
    ) -> NSLayoutManager.ControlCharacterAction {
        isSign(charIndex) ? .whitespace : action
    }

    func layoutManager(
        _ layoutManager: NSLayoutManager, boundingBoxForControlGlyphAt glyphIndex: Int,
        for textContainer: NSTextContainer, proposedLineFragment proposedRect: NSRect, glyphPosition: NSPoint,
        characterIndex charIndex: Int
    ) -> NSRect {
        NSRect(x: glyphPosition.x, y: 0, width: sign, height: line.height)
    }
}

/// The same with a color for each bracket, asked for while the letters are drawn: the text and its layout stay as they
/// are. An editor without bracket colors has the one above, which macOS never asks.
final class NCodeEditorBracketSetter: NCodeEditorSetter {
    /// The brackets of the rows that are drawn now, in the order of the text.
    var brackets: [NCodeDepth.Bracket] = []
    /// The color of each depth, then that of a bracket which nothing opened.
    var colors: [NSColor] = []

    func layoutManager(
        _ layoutManager: NSLayoutManager, shouldUseTemporaryAttributes attributes: [NSAttributedString.Key: Any] = [:],
        forDrawingToScreen toScreen: Bool, atCharacterIndex charIndex: Int, effectiveRange: NSRangePointer?
    ) -> [NSAttributedString.Key: Any]? {
        guard let range = effectiveRange, !brackets.isEmpty else {
            return attributes
        }
        // The first bracket at this place or after it.
        var (low, high) = (0, brackets.count)
        while low < high {
            let middle = (low + high) / 2
            if brackets[middle].place < charIndex {
                low = middle + 1
            } else {
                high = middle
            }
        }
        guard low < brackets.count, brackets[low].place < NSMaxRange(range.pointee) else {
            return attributes
        }
        let bracket = brackets[low]
        guard bracket.place == charIndex else {
            range.pointee = NSRange(location: charIndex, length: bracket.place - charIndex)
            return attributes
        }
        range.pointee = NSRange(location: charIndex, length: 1)
        var own = attributes
        own[.foregroundColor] = colors[bracket.color ?? colors.count - 1]
        return own
    }
}
