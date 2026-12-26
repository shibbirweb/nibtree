/// Cuts the languages that look like C into tokens. What needs no context gets its ink here: literals, comments,
/// keywords and signs. The readers then color the names, and take the ink of a sign where it is no operator.
struct NCodeTokenizer {
    let sheet: NCodeSheet
    let end: Int
    var spot: Int
    private(set) var tokens: [NCodeToken] = []
    private var newline = false
    /// Nothing closes a block comment from here on, so nobody looks for it again.
    private var hasNoCommentEnd = false

    init(sheet: NCodeSheet, range: Range<Int>) {
        self.sheet = sheet
        spot = range.lowerBound
        end = range.upperBound
    }

    var isDone: Bool { spot >= end }

    var unit: UInt16 { unit(0) }

    /// The unit so far from the one at hand, 0 past the end.
    func unit(_ offset: Int) -> UInt16 {
        spot + offset < end ? sheet.unit(spot + offset) : 0
    }

    func has(_ word: String, _ offset: Int = 0) -> Bool { sheet.has(word, at: spot + offset, before: end) }

    func skip(_ offset: Int = 0, while test: (UInt16) -> Bool) -> Int {
        sheet.skip(from: min(spot + offset, end), to: end, while: test)
    }

    mutating func add(_ kind: NCodeToken.Kind, to stop: Int, ink: NCodeInk = .plain, text: String? = nil) {
        let range = spot..<max(spot, min(stop, end))
        let isNamed = kind == .word || kind == .sign
        tokens.append(
            NCodeToken(
                kind: kind, text: isNamed ? text ?? sheet.string(range) : "", range: range, afterNewline: newline))
        if ink != .plain {
            sheet.mark(range, ink)
        }
        newline = false
        spot = range.upperBound
    }

    /// Steps over spaces; false when there are none.
    mutating func space() -> Bool {
        let start = spot
        while spot < end, sheet.unit(spot).isSpace {
            newline = newline || sheet.unit(spot) == .newline
            spot += 1
        }
        return spot > start
    }

    /// Colors what is no token, such as a comment.
    mutating func pass(to stop: Int, _ ink: NCodeInk) {
        let stop = max(spot, min(stop, end))
        if ink != .plain {
            sheet.mark(spot..<stop, ink)
        }
        spot = stop
    }

    /// `// to the end of the line`.
    mutating func lineComment() {
        pass(to: skip { $0 != .newline }, .comment)
    }

    /// The comment that starts here. False when it never ends and the language then reads its signs as code.
    mutating func blockComment(needsEnd: Bool) -> Bool {
        if !hasNoCommentEnd {
            if let stop = sheet.find("*/", in: min(spot + 2, end)..<end) {
                pass(to: stop + 2, .comment)
                return true
            }
            hasNoCommentEnd = true
        }
        if needsEnd {
            return false
        }
        pass(to: end, .comment)
        return true
    }

    /// The first of `signs` that is here, else one unit. `plain`: the signs that are no operators.
    mutating func sign(_ signs: [String], plain: Set<String>, ink: NCodeInk = .symbol) {
        let text = signs.first { has($0) } ?? sheet.string(spot..<spot + 1)
        // Half of an emoji is a unit too, and no operator.
        let isPlain = unit > 0x7E || plain.contains(text)
        add(.sign, to: spot + max(1, text.unicodeScalars.count), ink: isPlain ? .plain : ink)
    }

    /// The end of digits with `_` between them, letters of a base or a suffix, a fraction and an exponent.
    func numberEnd(exponents: Set<UInt16>) -> Int {
        var last: UInt16 = 0
        return skip { unit in
            let isSigned = (unit == UInt16(ascii: "+") || unit == UInt16(ascii: "-")) && exponents.contains(last | 0x20)
            last = unit
            return unit.isDigit || unit.isLetter || unit == UInt16(ascii: "_") || unit == UInt16(ascii: ".") || isSigned
        }
    }
}
