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
        case dashes(GMColorToken, radius: CGFloat)
        case disc(GMColorToken), circle(GMColorToken), square(GMColorToken)
        case task(isDone: Bool, isDocument: Bool)
        case fold(isOpen: Bool, GMColorToken)
        case picture(NCanvasImage)
        case note(NMarkdownNote)
    }

    var rect: CGRect
    let ink: Ink
}

/// Where the words of one block went, for a caret in them.
struct NMarkdownTrace {
    let lines: NMarkdownLines
    let rows: [NMarkdownLines.Row]
    let origin: CGPoint
    /// The width its rows were broken at.
    let room: CGFloat
    /// Where its words start in the sheet's text.
    let base: Int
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
    /// Images and other objects in a link.
    var linked: [(rect: CGRect, link: Int)] = []
    /// The blocks wider than the page: where each is, and all of it.
    var wides: [Int: (rect: CGRect, sheet: NMarkdownSheet)] = [:]
    let text = NSMutableString()
    /// In a preview: where source lines and ids are, and what the page still waits for.
    var anchors: [NMarkdownAnchor] = []
    var names: [String: CGFloat] = [:]
    var pending: [NMarkdownPending] = []
    /// In the rich editor: every block's words, nil elsewhere, and the rooms of the blocks without words.
    var traces: [NMarkdownTrace]?
    var atoms: [Int: CGRect] = [:]

    init(isTraced: Bool = false) {
        traces = isTraced ? [] : nil
    }

    /// Takes over the places of a block that is on a sheet of its own.
    func adopt(_ sheet: NMarkdownSheet, at origin: CGPoint) {
        anchors += sheet.anchors.map { NMarkdownAnchor(line: $0.line, top: $0.top + origin.y) }
        names.merge(sheet.names.mapValues { $0 + origin.y }) { own, _ in own }
        pending += sheet.pending.map {
            NMarkdownPending(rect: $0.rect.offsetBy(dx: origin.x, dy: origin.y), media: $0.media)
        }
    }

    // MARK: Pointing

    func press(at point: CGPoint) -> Press? {
        presses.first { $0.rect.contains(point) }?.press
    }

    func link(at point: CGPoint) -> Int? {
        words.first { $0.link != nil && $0.contains(point) }?.link
            ?? linked.first { $0.rect.contains(point) }?.link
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
