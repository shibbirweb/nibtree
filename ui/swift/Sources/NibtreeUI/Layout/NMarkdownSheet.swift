import AppKit
import CoreText
import NibtreeTokens
import SwiftUI

/// Something a sheet draws under its words.
struct NMarkdownPaint {
    enum Ink {
        /// `radius` rounds the corners at the left, the right or both.
        case fill(GMColorToken, alpha: CGFloat = 1, radius: CGFloat = 0, left: Bool = true, right: Bool = true)
        /// A key cap's border: a point, and two at the bottom.
        case cap(GMColorToken, radius: CGFloat)
        case disc(GMColorToken), circle(GMColorToken), square(GMColorToken)
        case task(isDone: Bool, isDocument: Bool)
        case fold(isOpen: Bool, GMColorToken)
        case picture(NCanvasImage)
    }

    var rect: CGRect
    let ink: Ink
}

/// Rendered Markdown laid out for one width: everything to draw, where it can be clicked and what its text is.
final class NMarkdownSheet: @unchecked Sendable {
    /// Words of one face on one row.
    struct Word {
        let line: CTLine
        let left: CGFloat
        let baseline: CGFloat
        let width: CGFloat
        let tone: GMColorToken
        /// The row they are on.
        let top: CGFloat
        let height: CGFloat
        /// Their place in the sheet's text, and in the line's own.
        let range: Range<Int>
        let local: Int
        let link: Int?

        func contains(_ point: CGPoint) -> Bool {
            point.y >= top && point.y < top + height && point.x >= left && point.x < left + width
        }

        /// Where the character at `position` of the sheet's text starts.
        func offset(_ position: Int) -> CGFloat {
            left + CGFloat(CTLineGetOffsetForStringIndex(line, local + position - range.lowerBound, nil))
        }
    }

    enum Press {
        case task(Int), fold(Int)
    }

    var size = CGSize.zero
    var paints: [NMarkdownPaint] = []
    var words: [Word] = []
    var presses: [(rect: CGRect, press: Press)] = []
    /// The blocks wider than the page: where each is, and all of it.
    var wides: [Int: (rect: CGRect, sheet: NMarkdownSheet)] = [:]
    let text = NSMutableString()

    // MARK: Pointing

    func press(at point: CGPoint) -> Press? {
        presses.first { $0.rect.contains(point) }?.press
    }

    func link(at point: CGPoint) -> Int? {
        words.first { $0.link != nil && $0.contains(point) }?.link
    }

    /// The character nearest to `point`, for selecting.
    func position(at point: CGPoint) -> Int? {
        func distance(_ word: Word) -> CGFloat {
            max(word.top - point.y, point.y - word.top - word.height, 0)
        }
        // A list's numbers are not part of the text.
        let written = words.filter { !$0.range.isEmpty }
        guard let nearest = written.map(distance).min() else {
            return nil
        }
        let row = written.filter { distance($0) == nearest }
        let word = row.min { side($0, point.x) < side($1, point.x) }
        guard let word else {
            return nil
        }
        let index = CTLineGetStringIndexForPosition(word.line, CGPoint(x: point.x - word.left, y: 0))
        let position = word.range.lowerBound + index - word.local
        return min(max(position, word.range.lowerBound), word.range.upperBound)
    }

    private func side(_ word: Word, _ x: CGFloat) -> CGFloat {
        max(word.left - x, x - word.left - word.width, 0)
    }

    /// The word around `position`, as a double click selects it.
    func word(at position: Int) -> Range<Int>? {
        guard position < text.length else {
            return nil
        }
        let range = NSAttributedString(string: text as String).doubleClick(at: position)
        return range.location..<(range.location + range.length)
    }

    func string(_ range: Range<Int>) -> String {
        let all = range.clamped(to: 0..<text.length)
        return text.substring(with: NSRange(location: all.lowerBound, length: all.count))
            .replacingOccurrences(of: "\u{FFFC}", with: "")
    }
}
