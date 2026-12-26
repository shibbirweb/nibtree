/// Colors Python the way CodeMirror does on the web.
struct NCodePython {
    /// What the token before says about a name.
    private enum Before {
        case other, function, type, dot
    }

    private static let keywords: Set<String> = [
        "and", "as", "assert", "async", "await", "break", "class", "continue", "def", "del", "elif", "else", "except",
        "finally", "for", "from", "global", "if", "import", "in", "is", "lambda", "nonlocal", "not", "or", "pass",
        "raise", "return", "try", "while", "with", "yield",
    ]
    private static let operators = [
        "**=", "//=", "<<=", ">>=", "...", "**", "//", "<<", ">>", "<=", ">=", "==", "!=", "<>", "->", ":=", "+=", "-=",
        "*=", "/=", "%=", "@=", "&=", "|=", "^=",
    ]

    private let sheet: NCodeSheet
    private let end: Int
    private var spot: Int
    /// The brackets open here: a line that ends inside of them ends no statement.
    private var depth = 0
    private var startsStatement: Bool
    /// The token before is a value, so a `*` multiplies.
    private var afterValue = false
    /// In an import's or a decorator's name, whose parts are no properties.
    private var inPath = false
    private var before = Before.other

    static func paint(_ sheet: NCodeSheet, _ range: Range<Int>, isStatement: Bool = true) {
        var python = NCodePython(sheet: sheet, range: range, isStatement: isStatement)
        while python.spot < python.end {
            python.token()
        }
    }

    private init(sheet: NCodeSheet, range: Range<Int>, isStatement: Bool) {
        self.sheet = sheet
        spot = range.lowerBound
        end = range.upperBound
        startsStatement = isStatement
    }

    private mutating func take(to stop: Int, _ ink: NCodeInk, value: Bool = false) {
        let stop = max(spot + 1, min(stop, end))
        if ink != .plain {
            sheet.mark(spot..<stop, ink)
        }
        spot = stop
        startsStatement = false
        afterValue = value
        before = .other
    }

    private mutating func token() {
        let unit = sheet.unit(spot)
        if unit == .newline {
            if depth == 0 {
                (startsStatement, afterValue, inPath, before) = (true, false, false, .other)
            }
            spot += 1
        } else if unit.isSpace {
            spot += 1
        } else if unit == UInt16(ascii: "#") {
            let stop = sheet.skip(from: spot, to: end) { $0 != .newline }
            sheet.mark(spot..<stop, .comment)
            spot = stop
        } else if let quote = quoteStart() {
            string(quote)
        } else if unit.isDigit || (unit == UInt16(ascii: ".") && sheet.unit(spot + 1).isDigit && !afterValue) {
            number()
        } else if unit.startsName {
            word()
        } else {
            sign(unit)
        }
    }

    private mutating func number() {
        let isHex = sheet.unit(spot + 1) | 0x20 == UInt16(ascii: "x")
        var stop = spot + 1
        while stop < end {
            let unit = sheet.unit(stop)
            let isSign = unit == UInt16(ascii: "+") || unit == UInt16(ascii: "-")
            let isExponent = isSign && !isHex && sheet.unit(stop - 1) | 0x20 == UInt16(ascii: "e")
            guard unit.isDigit || unit.startsName || unit == UInt16(ascii: ".") || isExponent else {
                break
            }
            stop += 1
        }
        take(to: stop, .number, value: true)
    }

    // MARK: Names

    private mutating func word() {
        let stop = sheet.skip(from: spot, to: end) { $0.startsName || $0.isDigit }
        let name = sheet.string(spot..<stop)
        switch before {
        case .function: take(to: stop, .function, value: true)
        case .type: take(to: stop, .type, value: true)
        case .dot where !(inPath && Self.keywords.contains(name)):
            take(to: stop, inPath ? .plain : .property, value: true)
        case .dot, .other: plainWord(name, to: stop)
        }
    }

    private mutating func plainWord(_ name: String, to stop: Int) {
        if name == "True" || name == "False" {
            take(to: stop, .constant, value: true)
        } else if name == "None" {
            take(to: stop, .keyword, value: true)
        } else if Self.keywords.contains(name) {
            let opensPath = name == "import" || (name == "from" && startsStatement)
            take(to: stop, .keyword)
            inPath = inPath || opensPath
            before = name == "def" ? .function : name == "class" ? .type : .other
        } else if startsStatement, isSoftKeyword(name, to: stop) {
            take(to: stop, .keyword)
        } else {
            take(to: stop, .plain, value: true)
        }
    }

    /// `match` and `case` of a block, and Python 2's `print`.
    private func isSoftKeyword(_ name: String, to stop: Int) -> Bool {
        let next = sheet.skip(from: stop, to: end) { $0 == 32 || $0 == 9 }
        let unit = sheet.unit(next)
        if name == "print" {
            return ![.newline, UInt16(ascii: "("), UInt16(ascii: "."), UInt16(ascii: "#"), 0].contains(unit)
        }
        guard name == "match" || name == "case" else {
            return false
        }
        let opens = "([{\"'-*".utf16.contains(unit)
        guard unit.startsName || unit.isDigit || opens else {
            return false
        }
        var last = sheet.skip(from: next, to: end) { $0 != .newline && $0 != UInt16(ascii: "#") }
        while last > next, sheet.unit(last - 1).isSpace {
            last -= 1
        }
        return sheet.unit(last - 1) == UInt16(ascii: ":") || (name == "case" && isOneLine(next, last))
    }

    /// `case 1: return`.
    private func isOneLine(_ start: Int, _ stop: Int) -> Bool {
        start < stop && sheet.find(": ", in: start..<stop) != nil
    }

    // MARK: Signs

    private mutating func sign(_ unit: UInt16) {
        let text = Self.operators.first { sheet.has($0, at: spot, before: end) }
        let stop = spot + (text?.utf16.count ?? 1)
        switch unit {
        case UInt16(ascii: "("), UInt16(ascii: "["), UInt16(ascii: "{"):
            depth += 1
            take(to: stop, .plain)
            inPath = false
        case UInt16(ascii: ")"), UInt16(ascii: "]"), UInt16(ascii: "}"):
            depth = max(0, depth - 1)
            take(to: stop, .plain, value: true)
        case UInt16(ascii: ".") where text == nil:
            take(to: stop, .symbol)
            before = .dot
        case UInt16(ascii: "@") where startsStatement:
            take(to: stop, .meta)
            inPath = true
        case UInt16(ascii: "*") where !afterValue && (text == nil || text == "**"):
            // It spreads, or stands for all names.
            take(to: stop, .keyword)
        case UInt16(ascii: "/") where !afterValue && text == nil:
            take(to: stop, .plain)
        case UInt16(ascii: ";"):
            take(to: stop, .plain)
            (startsStatement, inPath) = (true, false)
        case UInt16(ascii: ":") where text == nil:
            take(to: stop, .plain)
            startsStatement = depth == 0
        default:
            let isPlain = text == "..." || text == "->" || (text == nil && !"+-*/%@&|^~<>=".utf16.contains(unit))
            take(to: stop, isPlain ? .plain : .symbol, value: text == "...")
        }
    }

    // MARK: Strings

    /// Where the quote of a string that starts here is, after its letters; nil when none does.
    private func quoteStart() -> Int? {
        let start = sheet.skip(from: spot, to: min(spot + 2, end)) { "rbuf".utf16.contains($0 | 0x20) && $0.isLetter }
        let unit = sheet.unit(start)
        return start < end && (unit == UInt16(ascii: "\"") || unit == UInt16(ascii: "'")) ? start : nil
    }

    private mutating func string(_ start: Int) {
        let quote = sheet.unit(start)
        let isLong = start + 2 < end && sheet.unit(start + 1) == quote && sheet.unit(start + 2) == quote
        let isFormat = (spot..<start).contains { sheet.unit($0) | 0x20 == UInt16(ascii: "f") }
        var stop = start + (isLong ? 3 : 1)
        var holes: [Range<Int>] = []
        while stop < end {
            let unit = sheet.unit(stop)
            if unit == UInt16(ascii: "\\") {
                stop = min(stop + 2, end)
            } else if unit == quote, !isLong {
                stop += 1
                break
            } else if unit == quote, sheet.unit(stop + 1) == quote, sheet.unit(stop + 2) == quote {
                stop = min(stop + 3, end)
                break
            } else if unit == .newline, !isLong {
                break
            } else if isFormat, unit == UInt16(ascii: "{") {
                if sheet.unit(stop + 1) == unit {
                    stop = min(stop + 2, end)
                } else {
                    let close = holeEnd(stop, isLong: isLong)
                    holes.append(stop..<close)
                    stop = close
                }
            } else {
                stop += 1
            }
        }
        take(to: stop, .string, value: true)
        holes.forEach { hole($0) }
    }

    /// After the brace that closes the one at `start`, or at the end of the line.
    private func holeEnd(_ start: Int, isLong: Bool) -> Int {
        var (spot, depth) = (start, 0)
        while spot < end {
            let unit = sheet.unit(spot)
            if unit == UInt16(ascii: "{") {
                depth += 1
            } else if unit == UInt16(ascii: "}") {
                depth -= 1
                if depth == 0 {
                    return spot + 1
                }
            } else if unit == .newline, !isLong {
                return spot
            }
            spot += 1
        }
        return end
    }

    /// A format string's `{value!r:>10}`.
    private func hole(_ range: Range<Int>) {
        sheet.mark(range, .plain)
        let isClosed = sheet.unit(range.upperBound - 1) == UInt16(ascii: "}") && range.count > 1
        let last = isClosed ? range.upperBound - 1 : range.upperBound
        let inside = min(range.lowerBound + 1, last)..<last
        var depth = 0
        let colon = inside.first { index in
            let unit = sheet.unit(index)
            if "([{".utf16.contains(unit) {
                depth += 1
            } else if ")]}".utf16.contains(unit) {
                depth -= 1
            }
            return depth == 0 && unit == UInt16(ascii: ":")
        }
        var value = inside.lowerBound..<(colon ?? last)
        if value.count > 2, sheet.unit(value.upperBound - 2) == UInt16(ascii: "!"),
            "sra".utf16.contains(sheet.unit(value.upperBound - 1)) {
            sheet.mark(value.upperBound - 2..<value.upperBound, .keyword)
            value = value.lowerBound..<value.upperBound - 2
        }
        Self.paint(sheet, value, isStatement: false)
        if let colon {
            sheet.mark(min(colon + 1, last)..<last, .keyword)
        }
    }
}
