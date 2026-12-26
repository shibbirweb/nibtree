/// Cuts PHP into tokens. What is outside of `<?php ... ?>` is a page of HTML, whose pieces it notes.
struct NCodePHPLexer {
    static let keywords: Set<String> = [
        "abstract", "final", "for", "foreach", "while", "do", "if", "else", "elseif", "switch", "try", "catch",
        "finally", "return", "throw", "break", "continue", "default", "case", "endif", "endfor", "endforeach",
        "endswitch", "endwhile", "declare", "enddeclare", "goto", "match", "yield", "unset", "clone", "insteadof",
        "function", "fn", "trait", "implements", "extends", "const", "enum", "global", "interface", "use", "var",
        "include", "include_once", "require", "require_once", "namespace", "new", "from", "echo", "print", "array",
        "list", "as", "null", "public", "private", "protected", "readonly", "and", "or", "xor", "instanceof", "true",
        "false",
    ]
    private static let wordSigns: Set<String> = ["and", "or", "xor", "instanceof"]
    private static let signs = [
        "<=>", "===", "!==", "**=", "...", "<<=", ">>=", "??=", "?->", "->", "=>", "::", "#[", "++", "--", "**", "&&",
        "||", "??", "==", "!=", "<>", "<=", ">=", "<<", ">>", "+=", "-=", "*=", "/=", "%=", ".=", "&=", "|=", "^=",
    ]
    private static let plain: Set<String> = [
        "...", "->", "=>", "::", "#[", "(", ")", "[", "]", "{", "}", ",", ";", ":", "\\", "\"", "'", "`", "#",
    ]

    private(set) var base: NCodeTokenizer
    private(set) var texts: [Range<Int>] = []
    /// The open braces; true for one inside of a string.
    private var braces: [Bool] = []
    private var sheet: NCodeSheet { base.sheet }

    init(sheet: NCodeSheet, range: Range<Int>) {
        base = NCodeTokenizer(sheet: sheet, range: range)
        page()
        while !base.isDone {
            step()
        }
    }

    // MARK: The page around the code

    /// HTML up to the next `<?`, and that sign.
    private mutating func page() {
        let stop = sheet.find("<?", in: base.spot..<base.end) ?? base.end
        if stop > base.spot {
            texts.append(base.spot..<stop)
        }
        base.pass(to: stop, .plain)
        guard !base.isDone else {
            return
        }
        let name = sheet.string(base.spot + 2..<min(base.spot + 5, base.end)).lowercased()
        let length = name == "php" ? 5 : base.unit(2) == UInt16(ascii: "=") ? 3 : 2
        base.pass(to: base.spot + length, .meta)
    }

    private static func isName(_ unit: UInt16) -> Bool { unit.startsName || unit.isDigit }

    private func nameEnd(_ offset: Int) -> Int { base.skip(offset, while: Self.isName) }

    private mutating func step() {
        if base.space() {
            return
        }
        let unit = base.unit
        if base.has("?>") {
            // It ends the statement before it, too.
            base.add(.sign, to: base.spot, text: ";")
            base.pass(to: base.spot + 2, .meta)
            page()
        } else if base.has("//") || (unit == UInt16(ascii: "#") && base.unit(1) != UInt16(ascii: "[")) {
            lineComment()
        } else if base.has("/*"), base.blockComment(needsEnd: true) {
            return
        } else if unit == UInt16(ascii: "$"), base.unit(1).startsName {
            base.add(.variable, to: nameEnd(1))
        } else if unit | 0x20 == UInt16(ascii: "b"), base.unit(1) == UInt16(ascii: "'") {
            quoted(from: base.spot + 1)
        } else if unit == UInt16(ascii: "'") {
            quoted(from: base.spot)
        } else if unit == UInt16(ascii: "\"") {
            string(from: base.spot + 1)
        } else if unit | 0x20 == UInt16(ascii: "b"), base.unit(1) == UInt16(ascii: "\"") {
            string(from: base.spot + 2)
        } else if unit == UInt16(ascii: "`"), let stop = closed(from: base.spot) {
            base.add(.string, to: stop, ink: .string)
        } else if unit.startsName {
            word()
        } else if unit.isDigit || (unit == UInt16(ascii: ".") && base.unit(1).isDigit) {
            let isHex = base.unit(1) | 0x20 == UInt16(ascii: "x")
            base.add(.number, to: base.numberEnd(exponents: isHex ? [] : [UInt16(ascii: "e")]), ink: .number)
        } else if base.has("<<<"), let stop = documentEnd() {
            // The web gives these no color.
            base.add(.string, to: stop)
        } else {
            sign(unit)
        }
    }

    /// To the end of the line, or to the end of the code.
    private mutating func lineComment() {
        var stop = base.spot
        while stop < base.end, sheet.unit(stop) != .newline, !sheet.has("?>", at: stop, before: base.end) {
            stop += 1
        }
        base.pass(to: stop, .comment)
    }

    private mutating func word() {
        let stop = nameEnd(0)
        let name = sheet.string(base.spot..<stop)
        let lower = name.lowercased()
        let isShouted = ["static", "STATIC", "class", "CLASS"].contains(name)
        guard isShouted || Self.keywords.contains(lower) else {
            base.add(.word, to: stop)
            return
        }
        let ink: NCodeInk =
            switch lower {
            case "true", "false": .constant
            case "readonly": .plain
            default: Self.wordSigns.contains(lower) ? .symbol : .keyword
            }
        base.add(.word, to: stop, ink: ink, text: lower)
    }

    private mutating func sign(_ unit: UInt16) {
        if unit == UInt16(ascii: "{") {
            braces.append(false)
        } else if unit == UInt16(ascii: "}") {
            let isInString = braces.popLast() ?? false
            base.add(.sign, to: base.spot + 1)
            if isInString {
                string(from: base.spot)
            }
            return
        }
        base.sign(Self.signs, plain: Self.plain)
    }

    // MARK: Strings

    /// `'text'`, or to the end when nothing closes it.
    private mutating func quoted(from start: Int) {
        base.add(.string, to: closed(from: start) ?? base.end, ink: .string)
    }

    /// After the quote that closes the one at `start`, across lines.
    private func closed(from start: Int) -> Int? {
        let quote = sheet.unit(start)
        var stop = start + 1
        while stop < base.end {
            let unit = sheet.unit(stop)
            if unit == quote {
                return stop + 1
            }
            stop += unit == UInt16(ascii: "\\") ? 2 : 1
        }
        return nil
    }

    /// Text in double quotes from `start` to its end, or to a `{$` whose code comes next.
    private mutating func string(from start: Int) {
        var (stop, piece) = (start, base.spot)
        while stop < base.end {
            let unit = sheet.unit(stop)
            let next = stop + 1 < base.end ? sheet.unit(stop + 1) : 0
            if unit == UInt16(ascii: "\"") {
                sheet.mark(piece..<stop + 1, .string)
                base.add(.string, to: stop + 1)
                return
            }
            let isDollar = unit == UInt16(ascii: "$")
            if (unit == UInt16(ascii: "{") && next == UInt16(ascii: "$")) || (isDollar && next == UInt16(ascii: "{")) {
                sheet.mark(piece..<stop, .string)
                base.add(.string, to: stop)
                base.add(.sign, to: isDollar ? stop + 2 : stop + 1)
                braces.append(true)
                return
            }
            let special = isDollar && next.startsName ? variableEnd(stop) : escapeEnd(stop)
            if let special {
                sheet.mark(piece..<stop, .string)
                stop = min(special, base.end)
                piece = stop
            } else {
                stop += 1
            }
        }
        sheet.mark(piece..<base.end, .string)
        base.add(.string, to: base.end)
    }

    /// `$name`, `$name->part` or `$name[key]` in a string. Only a part and its name, a number and a minus have
    /// a color.
    private func variableEnd(_ start: Int) -> Int {
        let end = base.end
        let stop = sheet.skip(from: start + 1, to: end, while: Self.isName)
        let arrow = sheet.has("->", at: stop, before: end) ? 2 : sheet.has("?->", at: stop, before: end) ? 3 : 0
        if arrow > 0, stop + arrow < end, sheet.unit(stop + arrow).startsName {
            let part = sheet.skip(from: stop + arrow, to: end, while: Self.isName)
            if arrow == 3 {
                sheet.mark(stop..<stop + arrow, .symbol)
            }
            sheet.mark(start..<stop, .property)
            sheet.mark(stop + arrow..<part, .property)
            return part
        }
        guard stop < end, sheet.unit(stop) == UInt16(ascii: "[") else {
            return stop
        }
        var key = stop + 1
        if key < end, sheet.unit(key) == UInt16(ascii: "-") {
            sheet.mark(key..<key + 1, .symbol)
            key += 1
        }
        let isNumber = sheet.unit(key).isDigit
        let close = sheet.skip(from: key, to: end) { Self.isName($0) || $0 == UInt16(ascii: "$") }
        if isNumber {
            sheet.mark(key..<close, .number)
        }
        return close < end && sheet.unit(close) == UInt16(ascii: "]") ? close + 1 : close
    }

    /// After `\n`, `\x41`, `\101` or `\u{1F333}`; nil when none is here.
    private func escapeEnd(_ start: Int) -> Int? {
        guard sheet.unit(start) == UInt16(ascii: "\\"), start + 1 < base.end else {
            return nil
        }
        let next = sheet.unit(start + 1)
        if "nrtvef\\$\"{".utf16.contains(next) {
            return start + 2
        }
        if (48...55).contains(next) {
            return sheet.skip(from: start + 2, to: min(start + 5, base.end)) { (48...55).contains($0) }
        }
        func hexEnd(_ from: Int, _ limit: Int) -> Int {
            sheet.skip(from: from, to: min(limit, base.end)) {
                $0.isDigit || (UInt16(ascii: "a")...UInt16(ascii: "f")).contains($0 | 0x20)
            }
        }
        if next == UInt16(ascii: "x") {
            let stop = hexEnd(start + 2, start + 4)
            return stop > start + 2 ? stop : nil
        }
        if next == UInt16(ascii: "u"), sheet.unit(start + 2) == UInt16(ascii: "{") {
            let stop = hexEnd(start + 3, base.end)
            return stop < base.end && sheet.unit(stop) == UInt16(ascii: "}") ? stop + 1 : nil
        }
        return nil
    }

    /// The end of `<<<TEXT`, whose lines go on to one that starts with the same name.
    private func documentEnd() -> Int? {
        var start = base.skip(3) { $0 == 32 || $0 == 9 }
        let isQuoted = start < base.end && sheet.unit(start) == UInt16(ascii: "'")
        start += isQuoted ? 1 : 0
        let stop = sheet.skip(from: start, to: base.end, while: Self.isName)
        let name = sheet.string(start..<stop)
        guard stop > start, !sheet.unit(start).isDigit, name.utf8.count == stop - start else {
            return nil
        }
        var line = stop + (isQuoted ? 1 : 0)
        guard line < base.end, sheet.unit(line) == .newline else {
            return nil
        }
        while line < base.end {
            let text = sheet.skip(from: line + 1, to: base.end) { $0 == 32 || $0 == 9 }
            if sheet.has(name, at: text, before: base.end) {
                return text + name.utf8.count
            }
            line = sheet.skip(from: text, to: base.end) { $0 != .newline }
        }
        return nil
    }
}
