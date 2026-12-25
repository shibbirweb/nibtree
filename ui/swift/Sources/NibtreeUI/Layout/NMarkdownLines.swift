import AppKit
import CoreText
import SwiftUI

/// The words of one block, with their faces, broken into rows the way WebKit does: at ICU's line breaks, and inside a
/// word only when it is wider than the whole line (`overflow-wrap: break-word`).
final class NMarkdownLines: @unchecked Sendable {
    /// Words of one face, or one object.
    struct Span {
        var range: Range<Int>
        let face: NMarkdownFace
        var object: NMarkdownObject?
        /// A chip's room before its first and after its last words.
        var lead: CGFloat = 0
        var trail: CGFloat = 0
    }

    struct Row {
        /// What is on it, without the spaces at its end.
        let range: Range<Int>
        let width: CGFloat
        let height: CGFloat
        let baseline: CGFloat
    }

    let text: NSString
    let spans: [Span]
    let strut: NMarkdownFace
    let wraps: Bool
    private var typesetters: [Int: CTTypesetter] = [:]
    private var whole: [Int: CTLine] = [:]
    private var cuts: [Range<Int>]?
    /// The last rows asked for, which the rich editor asks for again with every key.
    private var fitted: (room: CGFloat?, rows: [Row])?

    init(text: String, spans: [Span], strut: NMarkdownFace, wraps: Bool) {
        self.text = text as NSString
        self.spans = spans
        self.strut = strut
        self.wraps = wraps
    }

    // MARK: Measuring

    @MainActor
    private func typesetter(_ index: Int) -> CTTypesetter {
        if let known = typesetters[index] {
            return known
        }
        let span = spans[index]
        let words = text.substring(with: NSRange(location: span.range.lowerBound, length: span.range.count))
        let made = CTTypesetterCreateWithAttributedString(
            NTextEngine.attributed(words, font: NTypography.nsFont(span.face.key), kerning: 0, tabular: false))
        typesetters[index] = made
        return made
    }

    /// The words of a span in `range`, counted from the span's start.
    @MainActor
    func line(_ index: Int, _ range: Range<Int>) -> CTLine {
        let isWhole = range == 0..<spans[index].range.count
        if isWhole, let known = whole[index] {
            return known
        }
        let made = CTTypesetterCreateLine(
            typesetter(index), CFRange(location: range.lowerBound, length: range.count))
        if isWhole {
            whole[index] = made
        }
        return made
    }

    /// Where the character at `position` starts in its span.
    @MainActor
    func offset(_ index: Int, _ position: Int) -> CGFloat {
        let span = spans[index].range
        return CGFloat(
            CTLineGetOffsetForStringIndex(line(index, 0..<span.count), position - span.lowerBound, nil))
    }

    /// The first span that ends after `position`.
    private func firstSpan(after position: Int) -> Int {
        var (low, high) = (0, spans.count)
        while low < high {
            let middle = (low + high) / 2
            if spans[middle].range.upperBound <= position {
                low = middle + 1
            } else {
                high = middle
            }
        }
        return low
    }

    /// The spans with something in `range`, and what.
    func pieces(_ range: Range<Int>) -> [(index: Int, range: Range<Int>)] {
        var pieces: [(index: Int, range: Range<Int>)] = []
        var index = firstSpan(after: range.lowerBound)
        while index < spans.count, spans[index].range.lowerBound < range.upperBound {
            pieces.append((index, spans[index].range.clamped(to: range)))
            index += 1
        }
        return pieces
    }

    @MainActor
    func width(_ range: Range<Int>, room: CGFloat?) -> CGFloat {
        pieces(range).reduce(0) { total, piece in
            let span = spans[piece.index]
            var width = total
            if let object = span.object {
                width += NMarkdownObjectBox(object, face: span.face, room: room).advance
            } else {
                width += offset(piece.index, piece.range.upperBound) - offset(piece.index, piece.range.lowerBound)
            }
            width += piece.range.lowerBound == span.range.lowerBound ? span.lead : 0
            return width + (piece.range.upperBound == span.range.upperBound ? span.trail : 0)
        }
    }

    // MARK: Breaking

    /// The stretches a row cannot break inside, each with the spaces or the line break after it.
    private func units() -> [Range<Int>] {
        if let cuts {
            return cuts
        }
        var found: [Range<Int>] = []
        let all = NSRange(location: 0, length: text.length)
        if wraps {
            let isSlash = { [text] (place: Int) in text.character(at: place) == NMarkdownUnit.slash }
            let isWordSlash = { [text] in isSlash($0) && text.character(at: $0 - 1) == NMarkdownUnit.space }
            let (page, whole) = (text as CFString, CFRange(location: 0, length: all.length))
            let tokenizer = CFStringTokenizerCreate(nil, page, whole, kCFStringTokenizerUnitLineBreak, nil)
            while CFStringTokenizerAdvanceToNextToken(tokenizer) != [] {
                let range = CFStringTokenizerGetCurrentTokenRange(tokenizer)
                var (start, end) = (found.last?.upperBound ?? 0, range.location + range.length)
                // WebKit does not break a line after a slash, but it does between a space and a slash.
                if start > 0, isSlash(start - 1), let last = found.popLast() {
                    (start, end) = (last.lowerBound, max(start, end))
                }
                for place in start..<max(start, end) where place > start && isWordSlash(place) {
                    found.append(start..<place)
                    start = place
                }
                found.append(contentsOf: end > start ? [start..<end] : [])
            }
            if let last = found.last?.upperBound ?? (all.length > 0 ? 0 : nil), last < all.length {
                found.append(last..<all.length)
            }
        } else {
            var start = 0
            while start < all.length {
                let rest = NSRange(location: start, length: all.length - start)
                let newline = text.range(of: "\n", options: .literal, range: rest)
                let end = newline.location == NSNotFound ? all.length : newline.location + 1
                found.append(start..<end)
                start = end
            }
        }
        cuts = found
        return found
    }

    /// `range` without the spaces and the line break at its end. Code keeps its spaces.
    private func trimmed(_ range: Range<Int>) -> Range<Int> {
        var end = range.upperBound
        while end > range.lowerBound {
            let unit = text.character(at: end - 1)
            guard unit == .newline || (wraps && unit == NMarkdownUnit.space) else {
                break
            }
            end -= 1
        }
        return range.lowerBound..<end
    }

    /// The rows in `room` points; nil breaks only where the text says so.
    @MainActor
    func rows(room: CGFloat?) -> [Row] {
        if let fitted, fitted.room == room {
            return fitted.rows
        }
        let rows = broken(room: room)
        fitted = (room, rows)
        return rows
    }

    @MainActor
    private func broken(room: CGFloat?) -> [Row] {
        let limit: CGFloat = wraps ? room.map { ($0 * 64).rounded(.up) / 64 + 0.01 } ?? .infinity : .infinity
        var rows: [Row] = []
        var start = 0
        var used: CGFloat = 0
        func end(at position: Int) {
            rows.append(row(trimmed(start..<position), room: room))
            start = position
            used = 0
        }
        for unit in units() {
            let core = trimmed(unit)
            let needed = width(core, room: room)
            if start < unit.lowerBound, used + needed > limit {
                end(at: unit.lowerBound)
            }
            if start == unit.lowerBound, needed > limit {
                for cut in split(core, limit: limit, room: room) {
                    end(at: cut)
                }
            }
            used += width(max(start, unit.lowerBound)..<unit.upperBound, room: room)
            if text.character(at: unit.upperBound - 1) == .newline {
                end(at: unit.upperBound)
            }
        }
        if start < text.length {
            end(at: text.length)
        }
        return rows
    }

    /// Where a word wider than the line breaks: between its characters.
    @MainActor
    private func split(_ word: Range<Int>, limit: CGFloat, room: CGFloat?) -> [Int] {
        var cuts: [Int] = []
        var start = word.lowerBound
        var last = start
        while last < word.upperBound {
            let character = text.rangeOfComposedCharacterSequence(at: last)
            let next = min(word.upperBound, character.location + character.length)
            if last > start, width(start..<next, room: room) > limit {
                cuts.append(last)
                start = last
            }
            last = next
        }
        return cuts
    }

    @MainActor
    private func row(_ range: Range<Int>, room: CGFloat?) -> Row {
        let own = NMarkdownMetrics.of(strut)
        var (above, below) = (own.above, own.below)
        for piece in pieces(range) {
            let span = spans[piece.index]
            if let object = span.object {
                let box = NMarkdownObjectBox(object, face: span.face, room: room)
                above = max(above, box.above)
                below = max(below, box.below)
            } else {
                let metrics = NMarkdownMetrics.of(span.face)
                above = max(above, metrics.above + span.face.raise)
                below = max(below, metrics.below - span.face.raise)
            }
        }
        return Row(
            range: range, width: width(range, room: room), height: max(own.height, above + below),
            baseline: own.baseline + above - own.above)
    }

    /// How far a row is from the left, by the block's alignment.
    func shift(_ row: Row, room: CGFloat) -> CGFloat {
        switch strut.align {
        case .leading: 0
        case .center: max(0, (room - row.width) / 2)
        case .trailing: max(0, room - row.width)
        }
    }

    /// The width the words need at least and like best, for a table's columns.
    @MainActor
    func bounds() -> (least: CGFloat, most: CGFloat) {
        let least = units().map { width(trimmed($0), room: 0) }.max() ?? 0
        return (least, rows(room: nil).map(\.width).max() ?? 0)
    }

    /// The character of a row nearest to `x`, counted from where the row's words start.
    @MainActor
    func offset(at x: CGFloat, in row: Row, room: CGFloat?) -> Int {
        var left: CGFloat = 0
        for piece in pieces(row.range) {
            let span = spans[piece.index]
            let width = width(piece.range, room: room)
            if x >= left + width {
                left += width
                continue
            }
            if span.object != nil {
                return x < left + width / 2 ? piece.range.lowerBound : piece.range.upperBound
            }
            let first = piece.range.lowerBound
            left += first == span.range.lowerBound ? span.lead : 0
            let spot = CGPoint(x: x - left + offset(piece.index, first), y: 0)
            let found = CTLineGetStringIndexForPosition(line(piece.index, 0..<span.range.count), spot)
            return min(max(first, span.range.lowerBound + found), piece.range.upperBound)
        }
        return row.range.upperBound
    }
}
