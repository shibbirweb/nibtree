/// Colors PHP the way CodeMirror does on the web, in the page of HTML that it is a part of. Most of it has its ink from
/// the lexer; this finds the names of functions and classes, the types and what comes after an arrow.
struct NCodePHP: NCodeReader {
    private static let modifiers: Set<String> = [
        "public", "private", "protected", "static", "final", "abstract", "readonly", "var",
    ]
    private static let casts: Set<String> = [
        "int", "integer", "bool", "boolean", "float", "double", "real", "string", "array", "object", "unset",
    ]

    let sheet: NCodeSheet
    let tokens: [NCodeToken]
    let closers: [Int]
    var at = 0
    var depth = 0

    static func paint(_ sheet: NCodeSheet, _ range: Range<Int>) {
        let lexer = NCodePHPLexer(sheet: sheet, range: range)
        page(sheet, lexer.texts)
        let tokens = lexer.base.tokens
        var php = NCodePHP(sheet: sheet, tokens: tokens, closers: NCodeToken.closers(of: tokens))
        while !php.done {
            php.step()
        }
    }

    /// The pieces of HTML are one page: a tag may start before some code and end after it.
    private static func page(_ sheet: NCodeSheet, _ texts: [Range<Int>]) {
        let places = texts.flatMap { Array($0) }
        guard !places.isEmpty else {
            return
        }
        let page = NCodeSheet(String(decoding: places.map { sheet.unit($0) }, as: UTF16.self))
        guard page.text.count == places.count else {
            return
        }
        NCodeMarkup.paint(page, 0..<places.count, matching: false)
        for (place, ink) in zip(places, page.inks) where ink != .plain {
            sheet.mark(place..<place + 1, ink)
        }
    }

    /// A word that is no keyword.
    private func isName(_ index: Int) -> Bool {
        let token = token(index)
        return token.kind == .word && !NCodePHPLexer.keywords.contains(token.text)
            && token.text != "static" && token.text != "class"
    }

    private var isAfterValue: Bool {
        let last = token(at - 1)
        switch last.kind {
        case .variable, .number, .string: return true
        case .word: return isName(at - 1)
        case .sign: return last.text == ")" || last.text == "]" || last.text == "}"
        default: return false
        }
    }

    private var startsStatement: Bool {
        at == 0 || (token(at - 1).kind == .sign && [";", "{", "}", ":"].contains(token(at - 1).text))
    }

    // MARK: Anywhere

    /// The token at hand with all that belongs to it.
    private mutating func step() {
        let next = peek()
        if next.kind == .word {
            word(next.text)
            return
        }
        guard next.kind == .sign else {
            take()
            return
        }
        switch next.text {
        case "(" where isCast: enclosed { $0.take(.type) }
        case "(", "[", "{", "#[", "${": enclosed { $0.step() }
        case "->", "?->", "::":
            take()
            if peek().kind == .word || peek().kind == .variable {
                take(.property)
            }
        case "&" where !isAfterValue: takeBare()
        default: take()
        }
    }

    private mutating func word(_ text: String) {
        switch text {
        case "function", "fn": function()
        case "class": classes(isNamed: true, ink: .type)
        case "interface", "trait", "enum": classes(isNamed: true, ink: .plain)
        case "new":
            take()
            take(if: "readonly")
            if isNext("class") {
                classes(isNamed: false, ink: .plain)
            }
        case "catch":
            take()
            if isNext("(") {
                enclosed { php in
                    php.type()
                    php.take()
                }
            }
        default:
            if isNext("\\", 1) {
                // A part of a longer name.
                take(isName(at) ? .type : .plain)
            } else if startsStatement, isName(at), isNext(":", 1) {
                take(.property)
            } else {
                take()
            }
        }
    }

    /// `(int)`.
    private var isCast: Bool {
        closers[at] == at + 2 && peek(1).kind == .word && Self.casts.contains(peek(1).text.lowercased())
            && !(isAfterValue && token(at - 1).kind == .word)
    }

    // MARK: Functions and types

    private mutating func function() {
        take()
        if isNext("&") {
            takeBare()
        }
        if peek().kind == .word, isNext("(", 1) {
            take(isName(at) ? .function : .plain)
        }
        parameters()
        if take(if: "use"), isNext("(") {
            enclosed { $0.step() }
        }
        if take(if: ":") {
            type()
        }
    }

    private mutating func parameters() {
        guard isNext("(") else {
            return
        }
        enclosed { php in
            while php.isNext("#[") {
                php.enclosed { $0.step() }
            }
            php.skipModifiers()
            php.type()
            if php.isNext("&") {
                php.takeBare()
            }
            php.take(if: "...")
            while !php.done, !php.isNext(","), !php.isNext(")") {
                php.step()
            }
            php.take(if: ",")
        }
    }

    private mutating func skipModifiers() {
        while peek().kind == .word, Self.modifiers.contains(peek().text) {
            take()
        }
    }

    /// `?Name`, `A|B` or `Space\Name`, in one color with the signs inside of a name.
    private mutating func type() {
        while !done {
            let next = peek()
            if next.kind == .word || isNext("\\") {
                take(.type)
            } else if isNext("?") || isNext("|") {
                take()
            } else if isNext("&"), peek(1).kind == .word || isNext("\\", 1) || isNext("(", 1) {
                take()
            } else if isNext("(") {
                enclosed { $0.type() }
            } else {
                return
            }
        }
    }

    // MARK: Classes

    /// A class, an interface, a trait or an enum with what is in it.
    private mutating func classes(isNamed: Bool, ink: NCodeInk) {
        take()
        if isNamed, isName(at) {
            take(ink)
        }
        if take(if: ":") {
            type()
        }
        while !done, !isNext("{"), !isNext(";") {
            step()
        }
        if isNext("{") {
            enclosed { $0.member() }
        }
    }

    private mutating func member() {
        if isNext("#[") {
            enclosed { $0.step() }
            return
        }
        skipModifiers()
        switch peek().text {
        case "function" where peek().kind == .word:
            function()
            if isNext("{") {
                enclosed { $0.step() }
            }
            return
        case "const" where peek().kind == .word:
            take()
            if peek(1).kind == .word || isSign(["?", "\\"]) || isNext("|", 1) || isNext("\\", 1) {
                constantType()
            }
        case "case" where peek().kind == .word: take()
        case "use" where peek().kind == .word: break
        default: type()
        }
        while !done, !isNext(";"), !isNext("}") {
            let isList = isNext("{")
            step()
            if isList {
                return
            }
        }
        take(if: ";")
    }

    /// The type of a constant, whose name is the last word before the `=`.
    private mutating func constantType() {
        while !done, !isNext("=", 1), !isNext(";") {
            take(peek().kind == .word || isNext("\\") ? .type : .plain)
        }
    }
}
