/// Colors what is inside a Markdown paragraph or heading: emphasis, code, links, addresses, escapes and tags.
struct NCodeMarkdownInline {
    /// A run of `*` or `_` that may open or close emphasis; what is used of it is taken off.
    private struct Run {
        let unit: UInt16
        var start: Int
        var count: Int
        let length: Int
        let opens: Bool
        let closes: Bool
    }

    /// A `[` or `![` waiting for its `]`.
    private struct Bracket {
        let start: Int
        /// Where the link's words start.
        let inside: Int
        let image: Bool
        /// How many runs came before it.
        let runs: Int
        /// False once a link closed inside it: links do not nest.
        var usable = true
    }

    private let sheet: NCodeSheet
    private let start: Int
    private let end: Int
    private var spot: Int
    private var runs: [Run] = []
    private var brackets: [Bracket] = []

    static func paint(_ sheet: NCodeSheet, _ range: Range<Int>) {
        var inline = NCodeMarkdownInline(sheet: sheet, range: range)
        while inline.spot < inline.end {
            inline.step()
        }
        inline.emphasize(from: 0)
    }

    private init(sheet: NCodeSheet, range: Range<Int>) {
        self.sheet = sheet
        start = range.lowerBound
        end = range.upperBound
        spot = range.lowerBound
    }

    private static func isPunctuation(_ unit: UInt16) -> Bool {
        unit > 32 && unit < 127 && !unit.isLetter && !unit.isDigit
    }

    private mutating func step() {
        let unit = sheet.unit(spot)
        switch unit {
        case UInt16(ascii: "\\"):
            let escapes = spot + 1 < end && Self.isPunctuation(sheet.unit(spot + 1))
            if escapes {
                sheet.mark(spot..<spot + 2, .string)
            }
            if spot + 1 < end, sheet.unit(spot + 1) == .newline {
                // A break in the line.
                sheet.mark(spot..<spot + 1, .meta)
            }
            spot += escapes ? 2 : 1
        case UInt16(ascii: "`"):
            code()
        case UInt16(ascii: "<"):
            angle()
        case UInt16(ascii: "&"):
            let stop = sheet.skip(from: spot + 1, to: end) {
                $0.isLetter || $0.isDigit || $0 == UInt16(ascii: "#")
            }
            let closed = stop > spot + 1 && stop < end && sheet.unit(stop) == UInt16(ascii: ";")
            if closed {
                sheet.mark(spot..<stop + 1, .string)
            }
            spot = closed ? stop + 1 : spot + 1
        case UInt16(ascii: "*"), UInt16(ascii: "_"):
            run(unit)
        case UInt16(ascii: "!") where spot + 1 < end && sheet.unit(spot + 1) == UInt16(ascii: "["):
            brackets.append(Bracket(start: spot, inside: spot + 2, image: true, runs: runs.count))
            spot += 2
        case UInt16(ascii: "["):
            brackets.append(Bracket(start: spot, inside: spot + 1, image: false, runs: runs.count))
            spot += 1
        case UInt16(ascii: "]"):
            closeBracket()
        default:
            spot += 1
        }
    }

    private mutating func code() {
        let tick = UInt16(ascii: "`")
        let open = spot..<sheet.skip(from: spot, to: end) { $0 == tick }
        var next = open.upperBound
        while next < end {
            next = sheet.skip(from: next, to: end) { $0 != tick }
            let stop = sheet.skip(from: next, to: end) { $0 == tick }
            if stop - next == open.count {
                sheet.mark(open, .meta)
                sheet.mark(next..<stop, .meta)
                spot = stop
                return
            }
            next = stop
        }
        spot = open.upperBound
    }

    /// `<https://address>`, a comment or a tag.
    private mutating func angle() {
        if sheet.has("<!--", at: spot, before: end), let close = sheet.find("-->", in: min(spot + 4, end)..<end) {
            sheet.mark(spot..<close + 3, .comment)
            spot = close + 3
            return
        }
        let next = spot + 1 < end ? sheet.unit(spot + 1) : 0
        guard next.isLetter || next == UInt16(ascii: "/"), let close = sheet.find(">", in: spot..<end) else {
            spot += 1
            return
        }
        let inside = spot + 1..<close
        let text = sheet.text[inside]
        let spaced = text.contains { $0.isSpace }
        if !spaced, next.isLetter, text.contains(UInt16(ascii: ":")) || text.contains(UInt16(ascii: "@")) {
            sheet.mark(spot..<spot + 1, .meta)
            sheet.change(inside) { $0.underline = true }
            sheet.mark(close..<close + 1, .meta)
        } else {
            NCodeMarkup.paint(sheet, spot..<close + 1, matching: false)
        }
        spot = close + 1
    }

    // MARK: Emphasis

    private mutating func run(_ unit: UInt16) {
        let stop = sheet.skip(from: spot, to: end) { $0 == unit }
        let before = spot > start ? sheet.unit(spot - 1) : 32
        let after = stop < end ? sheet.unit(stop) : 32
        let (signBefore, signAfter) = (Self.isPunctuation(before), Self.isPunctuation(after))
        let left = !after.isSpace && (!signAfter || before.isSpace || signBefore)
        let right = !before.isSpace && (!signBefore || after.isSpace || signAfter)
        let words = unit == UInt16(ascii: "_")
        runs.append(
            Run(
                unit: unit, start: spot, count: stop - spot, length: stop - spot,
                opens: left && (!words || !right || signBefore), closes: right && (!words || !left || signAfter)))
        spot = stop
    }

    /// Pairs the runs from `first` on, as CommonMark does, and forgets them.
    private mutating func emphasize(from first: Int) {
        for index in runs.indices.dropFirst(first) where runs[index].closes {
            while runs[index].count > 0, let open = opener(of: index, from: first) {
                let used = min(2, runs[index].count, runs[open].count)
                let openStop = runs[open].start + runs[open].count
                let marks = (openStop - used..<openStop, runs[index].start..<runs[index].start + used)
                sheet.mark(marks.0, .meta)
                sheet.mark(marks.1, .meta)
                sheet.change(marks.0.lowerBound..<marks.1.upperBound) { ink in
                    if used == 2 {
                        ink.bold = true
                    } else {
                        ink.italic = true
                    }
                }
                runs[open].count -= used
                runs[index].count -= used
                runs[index].start += used
                for between in open + 1..<index {
                    runs[between].count = 0
                }
            }
        }
        runs.removeSubrange(min(first, runs.count)...)
    }

    private func opener(of index: Int, from first: Int) -> Int? {
        let close = runs[index]
        return (first..<index).last { candidate in
            let open = runs[candidate]
            guard open.opens, open.count > 0, open.unit == close.unit else {
                return false
            }
            // A run that could do both pairs only when the lengths do not add up to a multiple of three.
            let both = open.closes || close.opens
            let thirds = (open.length + close.length) % 3 == 0 && open.length % 3 != 0
            return !(both && thirds)
        }
    }

    // MARK: Links

    private mutating func closeBracket() {
        let close = spot
        spot += 1
        guard let bracket = brackets.popLast(), bracket.usable else {
            return
        }
        let next = spot < end ? sheet.unit(spot) : 0
        let empty = sheet.skip(from: bracket.inside, to: close) { $0.isSpace } == close
        if empty, next != UInt16(ascii: "("), next != UInt16(ascii: "[") {
            return
        }
        emphasize(from: bracket.runs)
        sheet.mark(bracket.start..<bracket.inside, .meta)
        sheet.mark(close..<close + 1, .meta)
        if next == UInt16(ascii: "(") {
            address()
        } else if next == UInt16(ascii: "["), let stop = sheet.find("]", in: spot..<end) {
            sheet.mark(spot..<stop + 1, .property)
            spot = stop + 1
        }
        sheet.change(bracket.start..<spot) { $0.underline = true }
        if !bracket.image {
            for index in brackets.indices where !brackets[index].image {
                brackets[index].usable = false
            }
        }
    }

    /// `(address "title")` after a link's words. Nothing is colored when it does not close.
    private mutating func address() {
        var from = sheet.skip(from: spot + 1, to: end) { $0.isSpace }
        var depth = 0
        while from < end, !sheet.unit(from).isSpace {
            if sheet.unit(from) == UInt16(ascii: "(") {
                depth += 1
            } else if sheet.unit(from) == UInt16(ascii: ")") {
                if depth == 0 {
                    break
                }
                depth -= 1
            }
            from += 1
        }
        let title = sheet.skip(from: from, to: end) { $0.isSpace }
        var titleEnd = title
        if title < end, sheet.unit(title) == UInt16(ascii: "\"") || sheet.unit(title) == UInt16(ascii: "'") {
            titleEnd = sheet.quoteEnd(from: title, to: end, escapes: false)
        }
        let close = sheet.skip(from: titleEnd, to: end) { $0.isSpace }
        guard close < end, sheet.unit(close) == UInt16(ascii: ")") else {
            return
        }
        sheet.mark(spot..<spot + 1, .meta)
        sheet.mark(title..<titleEnd, .string)
        sheet.mark(close..<close + 1, .meta)
        spot = close + 1
    }
}
