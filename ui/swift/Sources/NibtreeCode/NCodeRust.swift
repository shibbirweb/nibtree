/// Colors Rust the way CodeMirror does on the web. Its parser tells types, names being made and fields apart by where
/// they stand, so this reads items, expressions, types and patterns, each in a file of its own.
struct NCodeRust {
    static let keywords: Set<String> = [
        "as", "async", "await", "break", "const", "continue", "crate", "dyn", "else", "enum", "extern", "fn", "for",
        "if", "impl", "in", "let", "loop", "match", "mod", "move", "mut", "pub", "ref", "return", "self", "static",
        "struct", "super", "trait", "type", "unsafe", "use", "where", "while", "_",
    ]
    private static let operators = [
        "<<=", ">>=", "..=", "...", "..", "::", "->", "=>", "==", "!=", "<=", ">=", "&&", "||", "<<", ">>", "+=", "-=",
        "*=", "/=", "%=", "&=", "|=", "^=",
    ]
    private static let plainSigns: Set<String> = [
        "..=", "...", "..", "::", "->", "=>", "(", ")", "[", "]", "{", "}", ",", ";", ":", ".", "#", "?", "@", "$", "~",
        "\\",
    ]

    let sheet: NCodeSheet
    let end: Int
    var spot: Int
    /// In the condition of an `if let`.
    var isChain = false
    /// How many expressions, types and patterns are being read, one in the other.
    var depth = 0

    static func paint(_ sheet: NCodeSheet, _ range: Range<Int>) {
        var rust = NCodeRust(sheet: sheet, end: range.upperBound, spot: range.lowerBound)
        while !rust.isDone {
            let start = rust.spot
            rust.statements()
            // A closing bracket without its opener.
            if rust.spot == start {
                rust.sign()
            }
        }
    }

    // MARK: Tokens

    /// Skips spaces and colors comments, up to the next token.
    mutating func settle() {
        while spot < end {
            if sheet.unit(spot).isSpace {
                spot += 1
            } else if sheet.has("//", at: spot, before: end) {
                mark(to: sheet.skip(from: spot, to: end) { $0 != .newline }, .comment)
            } else if sheet.has("/*", at: spot, before: end) {
                mark(to: commentEnd(), .comment)
            } else {
                return
            }
        }
    }

    /// Comments nest.
    private func commentEnd() -> Int {
        var (stop, depth) = (spot, 0)
        while stop < end {
            if sheet.has("/*", at: stop, before: end) {
                depth += 1
                stop += 2
            } else if sheet.has("*/", at: stop, before: end) {
                depth -= 1
                stop += 2
                if depth == 0 {
                    return stop
                }
            } else {
                stop += 1
            }
        }
        return end
    }

    var isDone: Bool {
        mutating get {
            settle()
            return spot >= end
        }
    }

    mutating func mark(to stop: Int, _ ink: NCodeInk) {
        let stop = max(spot + 1, min(stop, end))
        if ink != .plain {
            sheet.mark(spot..<stop, ink)
        }
        spot = stop
    }

    /// Whether the next token starts with `sign`.
    mutating func at(_ sign: String) -> Bool {
        settle()
        return sheet.has(sign, at: spot, before: end)
    }

    /// The word at hand without coloring it, or nil. `r#type` is one word.
    mutating func peek() -> String? {
        settle()
        let stop = wordEnd()
        return stop > spot ? sheet.string(spot..<stop) : nil
    }

    func wordEnd() -> Int {
        let start = sheet.has("r#", at: spot, before: end) && sheet.unit(spot + 2).startsName ? spot + 2 : spot
        guard start < end, sheet.unit(start).startsName else {
            return spot
        }
        return sheet.skip(from: start, to: end) { $0.startsName || $0.isDigit }
    }

    /// The first unit after the word at hand and the spaces that follow it.
    func afterWord() -> Int {
        sheet.skip(from: wordEnd(), to: end) { $0.isSpace }
    }

    func hasAfterWord(_ sign: String) -> Bool { sheet.has(sign, at: afterWord(), before: end) }

    mutating func word(_ ink: NCodeInk) { mark(to: wordEnd(), ink) }

    /// Takes `keyword` when it is next.
    @discardableResult
    mutating func keyword(_ keyword: String) -> Bool {
        guard peek() == keyword else {
            return false
        }
        word(.keyword)
        return true
    }

    /// One sign or bracket. Returns it.
    @discardableResult
    mutating func sign(isPlain: Bool = false) -> String {
        settle()
        guard spot < end else {
            return ""
        }
        let text = Self.operators.first { sheet.has($0, at: spot, before: end) } ?? sheet.string(spot..<spot + 1)
        mark(to: spot + text.utf16.count, isPlain || Self.plainSigns.contains(text) ? .plain : .symbol)
        return text
    }

    /// A string, a character, a number, a lifetime or a label; false when none is next.
    mutating func literal(isLabel: Bool = false) -> Bool {
        settle()
        let unit = sheet.unit(spot)
        if unit.isDigit {
            number()
            return true
        }
        if let stop = stringEnd() {
            let start = spot
            mark(to: stop, .string)
            bareEscapes(start..<min(stop, end))
            return true
        }
        guard unit == UInt16(ascii: "'") else {
            return false
        }
        let stop = sheet.skip(from: spot + 1, to: end) { $0.startsName || $0.isDigit }
        let next = sheet.skip(from: stop, to: end) { $0.isSpace }
        let isNamed = isLabel || (sheet.unit(next) == UInt16(ascii: ":") && sheet.unit(next + 1) != UInt16(ascii: ":"))
        mark(to: stop, isNamed && stop > spot + 1 ? .property : .plain)
        return true
    }

    private mutating func number() {
        var stop = sheet.skip(from: spot, to: end) { $0.isDigit || $0.isLetter || $0 == UInt16(ascii: "_") }
        let isDecimal = !sheet.string(spot..<min(spot + 2, end)).contains { $0.isLetter }
        let next = sheet.unit(stop + 1)
        // Not a range (`0..9`), nor a call (`1.max(2)`).
        if isDecimal, sheet.unit(stop) == UInt16(ascii: "."), next != UInt16(ascii: "."), !next.startsName {
            stop = sheet.skip(from: stop + 1, to: end) { $0.isDigit || $0.isLetter || $0 == UInt16(ascii: "_") }
        }
        let isSigned = sheet.unit(stop) == UInt16(ascii: "-") || sheet.unit(stop) == UInt16(ascii: "+")
        if isDecimal, isSigned, sheet.unit(stop - 1) | 0x20 == UInt16(ascii: "e"), sheet.unit(stop + 1).isDigit {
            stop = sheet.skip(from: stop + 1, to: end) { $0.isDigit || $0 == UInt16(ascii: "_") }
        }
        mark(to: stop, .number)
    }

    /// Where the string or the character that starts here ends; nil when none does.
    private func stringEnd() -> Int? {
        var start = spot
        if "bc".utf16.contains(sheet.unit(start)) {
            start += 1
        }
        if sheet.unit(start) == UInt16(ascii: "r") {
            let quote = sheet.skip(from: start + 1, to: end) { $0 == UInt16(ascii: "#") }
            if quote < end, sheet.unit(quote) == UInt16(ascii: "\"") {
                let close = "\"" + String(repeating: "#", count: quote - start - 1)
                return sheet.find(close, in: quote + 1..<max(quote + 1, end)).map { $0 + close.utf16.count } ?? end
            }
            return nil
        }
        let quote = sheet.unit(start)
        guard start < end, quote == UInt16(ascii: "\"") || quote == UInt16(ascii: "'") else {
            return nil
        }
        if quote == UInt16(ascii: "'") {
            return characterEnd(start)
        }
        var stop = start + 1
        while stop < end, sheet.unit(stop) != quote {
            stop += sheet.unit(stop) == UInt16(ascii: "\\") ? 2 : 1
        }
        return min(stop + 1, end)
    }

    /// After `'a'` or `'\n'`; nil for a lifetime.
    private func characterEnd(_ start: Int) -> Int? {
        let quote = sheet.unit(start)
        var stop = start + 2
        if sheet.unit(start + 1) == UInt16(ascii: "\\") {
            stop = sheet.skip(from: start + 3, to: end) { $0 != quote && $0 != .newline }
        } else if sheet.unit(start + 1) & 0xFC00 == 0xD800 {
            stop += 1
        }
        return stop < end && sheet.unit(stop) == quote ? stop + 1 : nil
    }

    /// Whether the word at hand is a macro's name: `println!(`, not `a != b`.
    func isMacro() -> Bool {
        let next = afterWord()
        return sheet.has("!", at: next, before: end) && sheet.unit(next + 1) != UInt16(ascii: "=")
    }

    /// `name!`, its name in `ink`, and what is in its brackets.
    mutating func macro(_ ink: NCodeInk) {
        word(ink)
        settle()
        mark(to: spot + 1, .function)
        if peek() != nil {
            // `macro_rules! name`.
            word(.plain)
        }
        settle()
        if "([{".utf16.contains(sheet.unit(spot)) {
            tokens()
        }
    }

    /// Everything up to the bracket that closes the one at hand, as a macro sees it: no names mean anything.
    mutating func tokens() {
        var depth = 0
        while !isDone {
            let unit = sheet.unit(spot)
            if "([{".utf16.contains(unit) {
                depth += 1
                sign()
            } else if ")]}".utf16.contains(unit) {
                depth -= 1
                sign()
                if depth <= 0 {
                    return
                }
            } else if !literal() {
                if wordEnd() > spot {
                    word(.plain)
                } else if unit == UInt16(ascii: "!") || unit == UInt16(ascii: "$") {
                    mark(to: spot + 1, unit == UInt16(ascii: "!") && sheet.unit(spot + 1) != UInt16(ascii: "=")
                        ? .function : .plain)
                } else {
                    sign()
                }
            }
        }
    }

    /// `#[derive(Debug)]`: all one color. The web gives `#![...]` none.
    mutating func attribute() {
        let isInner = sheet.unit(spot + 1) == UInt16(ascii: "!")
        let open = sheet.skip(from: spot, to: end) { $0 != UInt16(ascii: "[") }
        var (stop, depth) = (open, 0)
        while stop < end {
            let unit = sheet.unit(stop)
            if unit == UInt16(ascii: "[") {
                depth += 1
            } else if unit == UInt16(ascii: "]") {
                depth -= 1
            }
            stop += 1
            if depth == 0 {
                break
            }
        }
        mark(to: stop, isInner ? .plain : .meta)
    }
}
