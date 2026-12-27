import AppKit
import NibtreeCode

/// Puts a live editor's rows where WebKit has them: each as high as the web's line box, its baseline on a whole device
/// pixel, and breaking where `NCodeWrap` does.
class NCodeEditorSetter: NSObject, NSLayoutManagerDelegate {
    var line: NLineBox
    /// The room above the first row.
    let top: CGFloat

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
        guard charIndex > 0, let text = layoutManager.textStorage?.mutableString, charIndex < text.length else {
            return true
        }
        let start = max(0, charIndex - 2)
        let units = (start...charIndex).map { text.character(at: $0) }
        return NCodeWrap.breaks(units, before: charIndex - start)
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
