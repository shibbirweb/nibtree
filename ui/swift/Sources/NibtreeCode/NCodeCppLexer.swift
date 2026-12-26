/// Cuts C and C++ into tokens. The lines that start with `#` are no tokens: their colors do not depend on the code.
struct NCodeCppLexer {
    static let keywords: Set<String> = [
        "typedef", "struct", "union", "enum", "class", "typename", "decltype", "auto", "template", "operator",
        "friend", "noexcept", "namespace", "using", "requires", "concept", "import", "export", "module",
        "__attribute__", "__declspec", "__based", "extern", "static", "register", "thread_local", "inline", "const",
        "volatile", "restrict", "_Atomic", "mutable", "constexpr", "constinit", "consteval", "virtual", "explicit",
        "final", "override", "public", "private", "protected", "if", "else", "switch", "for", "while", "do", "case",
        "default", "return", "break", "continue", "goto", "throw", "try", "catch", "co_return", "co_yield",
        "co_await", "new", "sizeof", "delete", "static_assert", "NULL", "nullptr", "this", "__cdecl", "__clrcall",
        "__stdcall", "__fastcall", "__thiscall", "__vectorcall", "__restrict", "__uptr", "__sptr", "_unaligned",
        "__unaligned",
    ]
    static let sizes: Set<String> = ["signed", "unsigned", "long", "short"]
    static let primitives: Set<String> = [
        "bool", "char", "int", "float", "double", "void", "size_t", "ssize_t", "intptr_t", "uintptr_t", "charptr_t",
        "int8_t", "int16_t", "int32_t", "int64_t", "uint8_t", "uint16_t", "uint32_t", "uint64_t", "char8_t",
        "char16_t", "char32_t", "char64_t",
    ]
    static let constants: Set<String> = ["true", "false", "TRUE", "FALSE"]
    // `>` stands alone, so that two of them can close two lists of a template.
    private static let signs = [
        "<=>", "<<=", "...", "->", "::", "++", "--", "<<", "<=", ">=", "==", "!=", "&&", "||", "+=", "-=", "*=", "/=",
        "%=", "&=", "|=", "^=",
    ]
    private static let plain: Set<String> = [
        "...", "::", ".", "->", "(", ")", "[", "]", "{", "}", ",", ";", ":", "?", "=", "#", "\\",
        "\"", "'", "@", "$", "`",
    ]

    private(set) var base: NCodeTokenizer
    private var sheet: NCodeSheet { base.sheet }

    init(sheet: NCodeSheet, range: Range<Int>) {
        base = NCodeTokenizer(sheet: sheet, range: range)
        while !base.isDone {
            step()
        }
    }

    private static func startsName(_ unit: UInt16) -> Bool { unit.isLetter || unit == UInt16(ascii: "_") }

    private static func isName(_ unit: UInt16) -> Bool { startsName(unit) || unit.isDigit }

    private mutating func step() {
        if base.space() {
            return
        }
        let unit = base.unit
        if unit == UInt16(ascii: "\\"), base.unit(1) == .newline {
            base.pass(to: base.spot + 2, .plain)
        } else if comment() {
            return
        } else if unit == UInt16(ascii: "#"), directive() {
            return
        } else if let stop = rawEnd() ?? textEnd() {
            base.add(.string, to: stop, ink: .string)
            suffix()
        } else if Self.startsName(unit) {
            word()
        } else if unit.isDigit || (unit == UInt16(ascii: ".") && base.unit(1).isDigit) {
            base.add(.number, to: numberEnd(), ink: .number)
            suffix()
        } else {
            base.sign(Self.signs, plain: Self.plain)
        }
    }

    private mutating func comment() -> Bool {
        if base.has("/*") {
            return base.blockComment(needsEnd: false)
        }
        guard base.has("//") else {
            return false
        }
        base.pass(to: lineEnd(base.spot), .comment)
        return true
    }

    /// The end of a line, which goes on after a backslash.
    private func lineEnd(_ start: Int) -> Int {
        var stop = start
        while stop < base.end, sheet.unit(stop) != .newline {
            stop += sheet.unit(stop) == UInt16(ascii: "\\") ? 2 : 1
        }
        return min(stop, base.end)
    }

    private mutating func word() {
        let stop = base.skip(while: Self.isName)
        let name = sheet.string(base.spot..<stop)
        let ink: NCodeInk =
            if Self.constants.contains(name) {
                .constant
            } else if Self.keywords.contains(name) {
                .keyword
            } else {
                Self.primitives.contains(name) || Self.sizes.contains(name) ? .type : .plain
            }
        base.add(.word, to: stop, ink: ink)
    }

    /// The name right after a literal, as in `10ms`.
    private mutating func suffix() {
        if Self.startsName(base.unit) {
            base.pass(to: base.skip(while: Self.isName), .string)
        }
    }

    // MARK: Literals

    private func numberEnd() -> Int {
        let isHex = base.unit == UInt16(ascii: "0") && base.unit(1) | 0x20 == UInt16(ascii: "x")
        func isDigit(_ unit: UInt16) -> Bool {
            unit.isDigit || (isHex && (UInt16(ascii: "a")...UInt16(ascii: "f")).contains(unit | 0x20))
        }
        func digits(_ start: Int) -> Int {
            var stop = start
            while stop < base.end, isDigit(sheet.unit(stop)) || sheet.unit(stop) == UInt16(ascii: "'") {
                stop += 1
            }
            return stop
        }
        let hasBase = base.unit == UInt16(ascii: "0") && (isHex || base.unit(1) == UInt16(ascii: "b"))
        var stop = digits(base.spot + (hasBase ? 2 : 0))
        if stop < base.end, sheet.unit(stop) == UInt16(ascii: ".") {
            stop = digits(stop + 1)
        }
        if stop < base.end, "ep".utf16.contains(sheet.unit(stop) | 0x20) {
            stop += 1
            if stop < base.end, "+-".utf16.contains(sheet.unit(stop)) {
                stop += 1
            }
            stop = digits(stop)
        }
        return sheet.skip(from: stop, to: base.end) { "ulf".utf16.contains($0 | 0x20) }
    }

    /// After a string or a character, with `L`, `u`, `U` or `u8` before it. It ends with its line at the latest.
    private func textEnd() -> Int? {
        let start = quoteStart(["", "L", "u8", "u", "U"], quotes: "\"'")
        return start.map { sheet.quoteEnd(from: $0, to: base.end, escapes: true) }
    }

    private func quoteStart(_ leads: [String], quotes: String) -> Int? {
        leads.filter { base.has($0) }.map { base.spot + $0.utf16.count }.first {
            $0 < base.end && quotes.utf16.contains(sheet.unit($0))
        }
    }

    /// `R"mark(text)mark"`.
    private func rawEnd() -> Int? {
        guard let quote = quoteStart(["R", "LR", "uR", "UR", "u8R"], quotes: "\"") else {
            return nil
        }
        let open = sheet.skip(from: quote + 1, to: base.end) { $0 > 32 && $0 != 40 && $0 != 41 }
        guard open < base.end, sheet.unit(open) == UInt16(ascii: "(") else {
            return nil
        }
        let mark = sheet.text[quote + 1..<open]
        for index in open + 1..<max(open + 1, base.end) where sheet.unit(index) == UInt16(ascii: ")") {
            let stop = index + 1 + mark.count
            if stop < base.end, sheet.unit(stop) == UInt16(ascii: "\""), sheet.text[index + 1..<stop] == mark {
                return stop + 1
            }
        }
        return base.end
    }

    // MARK: Directives

    /// `#include <map>`, `#define NAME value` and the like, with the lines that go on after a backslash.
    private mutating func directive() -> Bool {
        let start = base.skip(1) { $0 == 32 || $0 == 9 }
        let stop = sheet.skip(from: start, to: base.end, while: Self.isName)
        guard stop > start, sheet.unit(start).isLetter else {
            return false
        }
        let name = sheet.string(start..<stop)
        base.pass(to: stop, .meta)
        blanks()
        switch name {
        case "include":
            let isSystem = base.unit == UInt16(ascii: "<")
            if isSystem {
                let close = base.skip { $0 != UInt16(ascii: ">") && $0 != .newline }
                base.pass(to: close + 1, .string)
            } else if base.unit == UInt16(ascii: "\"") {
                base.pass(to: sheet.quoteEnd(from: base.spot, to: base.end, escapes: true), .string)
            }
        case "define":
            base.pass(to: base.skip(while: Self.isName), .plain)
            if base.unit == UInt16(ascii: "(") {
                base.pass(to: base.skip { $0 != UInt16(ascii: ")") && $0 != .newline } + 1, .plain)
            }
            blanks()
            argument()
        case "ifdef", "ifndef": base.pass(to: base.skip(while: Self.isName), .plain)
        case "else", "endif": break
        default: argument()
        }
        return true
    }

    private mutating func blanks() {
        base.pass(to: base.skip { $0 == 32 || $0 == 9 }, .plain)
    }

    /// The rest of the line, up to a comment.
    private mutating func argument() {
        let end = lineEnd(base.spot)
        var stop = base.spot
        while stop < end, !sheet.has("//", at: stop, before: end), !sheet.has("/*", at: stop, before: end) {
            stop += 1
        }
        base.pass(to: stop, .meta)
    }
}
