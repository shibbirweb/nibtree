/// One word, literal or sign of a script.
struct NCodeToken: Sendable {
    enum Kind: Sendable {
        case word, number, string, template, regexp, sign, privateName, end
    }

    let kind: Kind
    /// Words and signs only: the parser compares them.
    let text: String
    let range: Range<Int>
    let afterNewline: Bool

    static let end = NCodeToken(kind: .end, text: "", range: 0..<0, afterNewline: true)
}

/// Cuts JavaScript or TypeScript into tokens. Literals and comments get their ink here, since they need no context.
struct NCodeScriptLexer {
    private static let long: Set<String> = [
        "...", "===", "!==", "**=", "&&=", "||=", "??=", "<<=",
    ]
    private static let short: Set<String> = [
        "=>", "==", "!=", "<=", "&&", "||", "??", "?.", "++", "--", "+=", "-=", "*=", "/=", "%=", "&=", "|=", "^=",
        "<<", "**",
    ]
    /// Words an operand follows, so a slash after them starts a regular expression.
    private static let beforeOperand: Set<String> = [
        "return", "typeof", "case", "in", "of", "do", "else", "void", "delete", "throw", "new", "instanceof", "await",
        "yield", "default", "extends",
    ]

    private let sheet: NCodeSheet
    private var spot: Int
    private let end: Int
    private var tokens: [NCodeToken] = []
    private var newline = false
    /// The open braces; true for a template's `${`.
    private var braces: [Bool] = []

    static func tokens(_ sheet: NCodeSheet, _ range: Range<Int>) -> [NCodeToken] {
        var lexer = NCodeScriptLexer(sheet: sheet, range: range)
        while lexer.spot < lexer.end {
            lexer.step()
        }
        return lexer.tokens
    }

    private init(sheet: NCodeSheet, range: Range<Int>) {
        self.sheet = sheet
        spot = range.lowerBound
        end = range.upperBound
    }

    private mutating func add(_ kind: NCodeToken.Kind, to stop: Int, ink: NCodeInk? = nil) {
        let range = spot..<max(spot, min(stop, end))
        let named = kind == .word || kind == .sign
        tokens.append(
            NCodeToken(kind: kind, text: named ? sheet.string(range) : "", range: range, afterNewline: newline))
        if let ink {
            sheet.mark(range, ink)
        }
        newline = false
        spot = range.upperBound
    }

    private mutating func step() {
        let unit = sheet.unit(spot)
        let next = spot + 1 < end ? sheet.unit(spot + 1) : 0
        if unit.isSpace {
            newline = newline || unit == .newline
            spot += 1
        } else if isNameStart(unit) {
            add(.word, to: nameEnd(spot))
        } else if unit.isDigit || (unit == UInt16(ascii: ".") && next.isDigit) {
            add(.number, to: numberEnd(), ink: .number)
        } else if unit == UInt16(ascii: "\"") || unit == UInt16(ascii: "'") {
            add(.string, to: sheet.quoteEnd(from: spot, to: end, escapes: true), ink: .string)
        } else if unit == UInt16(ascii: "`") {
            template(from: spot + 1)
        } else if unit == UInt16(ascii: "/"), next == unit || next == UInt16(ascii: "*") {
            comment(line: next == unit)
        } else if unit == UInt16(ascii: "#"), next == UInt16(ascii: "!"), tokens.isEmpty {
            comment(line: true)
        } else if unit == UInt16(ascii: "#"), isNameStart(next) {
            add(.privateName, to: nameEnd(spot + 1))
        } else if unit == UInt16(ascii: "/"), startsOperand, let stop = regexpEnd() {
            add(.regexp, to: stop, ink: .string)
        } else {
            sign(unit, next: next)
        }
    }

    private func isNameStart(_ unit: UInt16) -> Bool { unit.startsName || unit == UInt16(ascii: "$") }

    private func nameEnd(_ start: Int) -> Int {
        sheet.skip(from: start, to: end) { isNameStart($0) || $0.isDigit }
    }

    private func numberEnd() -> Int {
        var last: UInt16 = 0
        let based = sheet.unit(spot + 1) | 0x20 == UInt16(ascii: "x")
        return sheet.skip(from: spot, to: end) { unit in
            let exponent = !based && last | 0x20 == UInt16(ascii: "e")
            let signed = exponent && (unit == UInt16(ascii: "+") || unit == UInt16(ascii: "-"))
            last = unit
            return unit.isDigit || unit.isLetter || unit == UInt16(ascii: "_") || unit == UInt16(ascii: ".") || signed
        }
    }

    private mutating func comment(line: Bool) {
        let stop: Int
        if line {
            stop = sheet.skip(from: spot, to: end) { $0 != .newline }
        } else {
            let inside = min(spot + 2, end)..<end
            stop = sheet.find("*/", in: inside).map { $0 + 2 } ?? end
        }
        sheet.mark(spot..<stop, .comment)
        spot = stop
    }

    private var startsOperand: Bool {
        guard let last = tokens.last else {
            return true
        }
        switch last.kind {
        case .word: return Self.beforeOperand.contains(last.text)
        case .sign: return ![")", "]", "}", "++", "--"].contains(last.text)
        case .number, .string, .template, .regexp, .privateName, .end: return false
        }
    }

    /// The end of a regular expression with its flags, or nil when no slash closes it on this line.
    private func regexpEnd() -> Int? {
        var stop = spot + 1
        var listed = false
        while stop < end {
            let unit = sheet.unit(stop)
            switch unit {
            case .newline: return nil
            case UInt16(ascii: "\\"): stop += 1
            case UInt16(ascii: "["): listed = true
            case UInt16(ascii: "]"): listed = false
            case UInt16(ascii: "/") where !listed:
                return sheet.skip(from: stop + 1, to: end) { $0.isLetter }
            default: break
            }
            stop += 1
        }
        return nil
    }

    /// A template's text up to its end or its next `${`, which gets a token of its own.
    private mutating func template(from start: Int) {
        var stop = start
        while stop < end {
            let unit = sheet.unit(stop)
            if unit == UInt16(ascii: "`") {
                add(.template, to: stop + 1, ink: .string)
                return
            }
            if sheet.has("${", at: stop, before: end) {
                if stop > spot {
                    add(.template, to: stop, ink: .string)
                }
                add(.sign, to: stop + 2)
                braces.append(true)
                return
            }
            stop += unit == UInt16(ascii: "\\") ? 2 : 1
        }
        if spot < end {
            add(.template, to: end, ink: .string)
        }
    }

    private mutating func sign(_ unit: UInt16, next: UInt16) {
        if unit == UInt16(ascii: "{") {
            braces.append(false)
        } else if unit == UInt16(ascii: "}") {
            let inTemplate = braces.popLast() ?? false
            add(.sign, to: spot + 1)
            if inTemplate {
                template(from: spot)
            }
            return
        }
        // `>` always stands alone, so that two of them can close two type lists.
        let joins = next > 32 && !next.isLetter && !next.isDigit && unit != UInt16(ascii: ">")
        if joins, spot + 3 <= end, Self.long.contains(sheet.string(spot..<spot + 3)) {
            add(.sign, to: spot + 3)
        } else if joins, spot + 2 <= end, Self.short.contains(sheet.string(spot..<spot + 2)) {
            let optional = unit == UInt16(ascii: "?") && next == UInt16(ascii: ".")
            // `a ?.5 : b` is a condition, not a member.
            add(.sign, to: optional && sheet.unit(spot + 2).isDigit ? spot + 1 : spot + 2)
        } else {
            add(.sign, to: spot + 1)
        }
    }
}
