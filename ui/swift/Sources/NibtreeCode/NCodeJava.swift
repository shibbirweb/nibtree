/// Colors Java the way CodeMirror does on the web. The lexer inks keywords, literals and operators; this finds the
/// names that are declared and the types, as the web's parser does.
struct NCodeJava: NCodeReader {
    static let keywords: Set<String> = [
        "null", "instanceof", "this", "new", "super", "assert", "to", "with", "void", "class", "interface", "extends",
        "implements", "enum", "package", "import", "switch", "while", "for", "if", "else", "case", "default", "do",
        "break", "continue", "return", "try", "catch", "finally", "throw", "requires", "exports", "opens", "uses",
        "provides", "public", "private", "protected", "static", "transitive", "abstract", "final", "strictfp",
        "synchronized", "native", "transient", "volatile", "throws",
    ]
    static let modifiers: Set<String> = [
        "public", "private", "protected", "static", "abstract", "final", "strictfp", "synchronized", "native",
        "transient", "volatile", "default",
    ]
    static let primitives: Set<String> = ["byte", "short", "int", "long", "char", "float", "double", "boolean"]
    // `>` stands alone, so that two of them can close two lists of types.
    private static let signs = [
        "<<=", ">=", "->", "::", "...", "&&", "||", "==", "!=", "<=", "++", "--", "<<", "+=", "-=", "*=", "/=", "%=",
        "&=", "|=", "^=",
    ]
    private static let plain: Set<String> = [
        "->", "::", "...", "(", ")", "[", "]", "{", "}", ",", ";", ":", "@", "#", "\\", "\"", "'", "`",
    ]

    let sheet: NCodeSheet
    let tokens: [NCodeToken]
    let closers: [Int]
    var at = 0
    var depth = 0
    /// The color of a method's name where it is declared.
    var methodInk = NCodeInk.function

    static func paint(_ sheet: NCodeSheet, _ range: Range<Int>) {
        let tokens = Self.tokens(sheet, range)
        var java = NCodeJava(sheet: sheet, tokens: tokens, closers: NCodeToken.closers(of: tokens))
        while !java.done {
            let before = java.at
            java.item(inClass: false)
            if java.at == before {
                java.take()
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
            } else if lexer.has("/*"), lexer.blockComment(needsEnd: true) {
                continue
            } else if unit.startsName || unit == UInt16(ascii: "$") {
                word(&lexer)
            } else if unit.isDigit || (unit == UInt16(ascii: ".") && lexer.unit(1).isDigit) {
                let isHex = lexer.unit(1) | 0x20 == UInt16(ascii: "x")
                lexer.add(
                    .number, to: lexer.numberEnd(exponents: [UInt16(ascii: isHex ? "p" : "e")]), ink: .number)
            } else if let stop = textEnd(lexer) {
                lexer.add(.string, to: stop, ink: .string)
            } else if lexer.has("@interface") {
                lexer.add(.sign, to: lexer.spot + 10)
            } else {
                lexer.sign(signs, plain: plain)
            }
        }
        return lexer.tokens
    }

    /// Where the string or the character that starts here ends. One that does not end on its line is none.
    private static func textEnd(_ lexer: NCodeTokenizer) -> Int? {
        let sheet = lexer.sheet
        guard lexer.unit == UInt16(ascii: "\"") || lexer.unit == UInt16(ascii: "'") else {
            return nil
        }
        if lexer.has("\"\"\"") {
            let line = lexer.skip(3) { $0 == 32 || $0 == 9 }
            if line < lexer.end, sheet.unit(line) == .newline {
                return sheet.find("\"\"\"", in: line..<lexer.end).map { $0 + 3 } ?? lexer.end
            }
        }
        let stop = sheet.quoteEnd(from: lexer.spot, to: lexer.end, escapes: true)
        return stop > lexer.spot + 1 && sheet.unit(stop - 1) == lexer.unit ? stop : nil
    }

    private static func word(_ lexer: inout NCodeTokenizer) {
        let stop = lexer.skip { $0.startsName || $0.isDigit || $0 == UInt16(ascii: "$") }
        let name = lexer.sheet.string(lexer.spot..<stop)
        let ink: NCodeInk =
            name == "true" || name == "false" ? .constant
            : keywords.contains(name) ? .keyword : primitives.contains(name) ? .type : .plain
        lexer.add(.word, to: stop, ink: ink)
    }

    // MARK: Names and types

    /// A name, not a keyword or a primitive type.
    func isName(_ index: Int) -> Bool {
        let token = token(index)
        return token.kind == .word && !Self.keywords.contains(token.text) && !Self.primitives.contains(token.text)
            && token.text != "true" && token.text != "false"
    }

    private func isPrimitive(_ index: Int) -> Bool {
        let token = token(index)
        return token.kind == .word && (Self.primitives.contains(token.text) || token.text == "void")
    }

    /// Where the type that could start at `index` ends; nil when none does.
    func typeEnd(_ index: Int) -> Int? {
        var stop = index
        if isPrimitive(stop) {
            stop += 1
        } else {
            guard isName(stop) else {
                return nil
            }
            stop += 1
            while true {
                if isToken(stop, "<") {
                    guard let close = listEnd(stop) else {
                        return nil
                    }
                    stop = close
                } else if isToken(stop, "."), isName(stop + 1) {
                    stop += 2
                } else {
                    break
                }
            }
        }
        while isToken(stop, "["), isToken(stop + 1, "]") {
            stop += 2
        }
        return stop
    }

    /// After the `>` that closes the list of types at `index`; nil when it is no list.
    func listEnd(_ index: Int) -> Int? {
        var (stop, open) = (index, 0)
        while stop < tokens.count {
            let token = tokens[stop]
            stop += 1
            if token.kind == .sign {
                switch token.text {
                case "<": open += 1
                case ">":
                    open -= 1
                    if open == 0 {
                        return stop
                    }
                case ",", ".", "?", "&", "[", "]", "@": break
                default: return nil
                }
            } else if token.kind != .word {
                return nil
            }
        }
        return nil
    }

    /// One type, when one is here.
    mutating func type() {
        annotations()
        guard let stop = typeEnd(at) else {
            return
        }
        typed(to: stop)
    }

    /// Everything up to `stop` as types.
    mutating func typed(to stop: Int) {
        while at < stop, !done {
            if isName(at) {
                take(.type)
            } else if isSign(["<", ">", "?", "&"]) {
                takeBare()
            } else {
                take()
            }
        }
    }

    /// `<T extends Comparable<T>, U>`, whose first names are made here.
    mutating func typeParameters() {
        guard isNext("<"), let stop = listEnd(at) else {
            return
        }
        var (open, isNew) = (0, true)
        while at < stop {
            if isName(at) {
                take(isNew ? .function : .type)
                isNew = false
                continue
            }
            open += isNext("<") ? 1 : isNext(">") ? -1 : 0
            isNew = (isNew && isNext("<")) || (open == 1 && isNext(","))
            if isSign(["<", ">", "?", "&"]) {
                takeBare()
            } else {
                take()
            }
        }
    }

    /// `@Name(value = 1)`, as many as there are.
    mutating func annotations() {
        while isNext("@"), peek(1).kind == .word {
            take()
            take()
            while isNext("."), isName(at + 1) {
                take()
                take()
            }
            if isNext("(") {
                enclosed { $0.value() }
            }
        }
    }

    /// A value in an annotation or an array: another annotation, a list in braces or an expression.
    mutating func value() {
        if isNext("@") {
            annotations()
        } else if isNext("{") {
            enclosed { $0.value() }
        } else {
            expression()
        }
        take(if: ",")
    }
}
