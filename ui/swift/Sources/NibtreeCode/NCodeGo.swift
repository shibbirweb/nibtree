/// Colors Go the way CodeMirror does on the web. The lexer inks keywords, literals and operators; this finds the names
/// that are declared, the types and the fields, as the web's parser does.
struct NCodeGo: NCodeReader {
    static let keywords: Set<String> = [
        "func", "interface", "struct", "chan", "map", "const", "type", "var", "import", "package", "switch", "for",
        "go", "select", "return", "break", "continue", "goto", "fallthrough", "case", "if", "else", "defer", "range",
        "nil", "default",
    ]
    private static let signs = [
        "<<=", ">>=", "&^=", "...", "&&", "||", "==", "!=", "<=", ">=", "<-", ":=", "++", "--", "<<", ">>", "&^", "+=",
        "-=", "*=", "/=", "%=", "&=", "|=", "^=",
    ]
    private static let plain: Set<String> = [
        "...", "(", ")", "[", "]", "{", "}", ",", ";", ":", "@", "#", "$", "?", "\\",
    ]

    let sheet: NCodeSheet
    let tokens: [NCodeToken]
    let closers: [Int]
    var at = 0
    var depth = 0
    /// The last header had `.(type)`, so the cases under it are types.
    var switchesTypes = false

    static func paint(_ sheet: NCodeSheet, _ range: Range<Int>) {
        let tokens = Self.tokens(sheet, range)
        var go = NCodeGo(sheet: sheet, tokens: tokens, closers: NCodeToken.closers(of: tokens))
        while !go.done {
            let before = go.at
            go.statement()
            if go.at == before {
                go.take()
            }
        }
    }

    private static func tokens(_ sheet: NCodeSheet, _ range: Range<Int>) -> [NCodeToken] {
        var lexer = NCodeTokenizer(sheet: sheet, range: range)
        while !lexer.isDone {
            if lexer.space() {
                continue
            }
            let unit = lexer.unit
            if lexer.has("//") {
                lexer.lineComment()
            } else if lexer.has("/*"), lexer.blockComment(needsEnd: false) {
                continue
            } else if unit.startsName {
                word(&lexer)
            } else if unit.isDigit || (unit == UInt16(ascii: ".") && lexer.unit(1).isDigit) {
                let isHex = lexer.unit(1) | 0x20 == UInt16(ascii: "x")
                lexer.add(
                    .number, to: lexer.numberEnd(exponents: [UInt16(ascii: isHex ? "p" : "e")]), ink: .number)
            } else if unit == UInt16(ascii: "\"") || unit == UInt16(ascii: "'") {
                lexer.add(
                    .string, to: sheet.quoteEnd(from: lexer.spot, to: lexer.end, escapes: true), ink: .string)
            } else if unit == UInt16(ascii: "`"), let stop = rawEnd(lexer) {
                lexer.add(.string, to: stop, ink: .string)
            } else {
                lexer.sign(signs, plain: plain)
            }
        }
        return lexer.tokens
    }

    private static func rawEnd(_ lexer: NCodeTokenizer) -> Int? {
        let stop = lexer.skip(1) { $0 != UInt16(ascii: "`") }
        return stop < lexer.end ? stop + 1 : nil
    }

    private static func word(_ lexer: inout NCodeTokenizer) {
        let stop = lexer.skip { $0.startsName || $0.isDigit }
        let name = lexer.sheet.string(lexer.spot..<stop)
        let isConstant = name == "true" || name == "false"
        let isKeyword = keywords.contains(name) && name != "default"
        lexer.add(.word, to: stop, ink: isConstant ? .constant : isKeyword ? .keyword : .plain)
    }

    // MARK: Lines

    /// Whether a line's end puts a semicolon before the token at `index`.
    func isAfterLine(_ index: Int) -> Bool {
        let (last, next) = (token(index - 1), token(index))
        guard next.kind != .end, next.afterNewline else {
            return next.kind == .end
        }
        switch last.kind {
        case .number, .string: return true
        case .word:
            return !Self.keywords.contains(last.text)
                || ["nil", "break", "continue", "return", "fallthrough"].contains(last.text)
        case .sign: return [")", "]", "}", "++", "--"].contains(last.text)
        default: return false
        }
    }

    var isLineOver: Bool { isAfterLine(at) }

    /// A name, not a keyword.
    func isName(_ index: Int) -> Bool {
        let token = token(index)
        return token.kind == .word && !Self.keywords.contains(token.text)
    }

    /// Names with commas between them, each in `ink`.
    mutating func names(_ ink: NCodeInk) {
        while isName(at) {
            take(ink)
            guard isNext(","), isName(at + 1) else {
                return
            }
            take()
        }
    }

    /// Whether names with commas between them stand here before `sign`.
    func hasNames(before sign: String) -> Bool {
        var index = at
        while isName(index) {
            index += 1
            if isToken(index, sign) {
                return true
            }
            guard isToken(index, ",") else {
                return false
            }
            index += 1
        }
        return false
    }
}
