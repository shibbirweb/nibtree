/// Colors Kotlin and C# the way CodeMirror's legacy mode does on the web (`mode/clike.js`).
struct NCodeCurly: NCodeStreamMode {
    /// What is open at the end of a token.
    private enum Reader {
        case code, comment
        case nestedComment(depth: Int)
        case string(quote: NCodeLetter)
        /// `"..."` and `"""..."""` of Kotlin.
        case template(isTriple: Bool)
        /// `@"..."` of C#.
        case verbatim
    }

    /// What the token before was, as far as it matters.
    private enum Before {
        case other, definer, name, dot
    }

    private let language: NCodeCurlyLanguage
    private var reader = Reader.code
    private var scope = NCodeCurlyScope()
    private var before = Before.other
    private var typeEndsLine = false
    /// Of the token under way: its bracket or mark, and whether it is a word like `class`.
    private var mark: NCodeLetter?
    private var startsStatement = false
    private var defines = false

    private init(_ language: NCodeCurlyLanguage) {
        self.language = language
    }

    static func paint(_ sheet: NCodeSheet, _ range: Range<Int>, _ language: NCodeCurlyLanguage) {
        paint(sheet, range, NCodeCurly(language))
    }

    mutating func token(_ stream: inout NCodeStream) -> NCodeStreamStyle {
        if stream.eatSpace() {
            endLine(stream)
            return .plain
        }
        mark = nil
        startsStatement = false
        defines = false
        var style = read(&stream)
        if style == .comment || style == .meta {
            return style
        }
        scope.read(mark, startsStatement: startsStatement, hasStatements: language.hasStatements, stream)
        if style == .variable, before == .definer || (language.typeFirst && isDefinition(stream)) {
            style = .definition
        }
        if defines {
            before = .definer
        } else {
            switch style {
            case .variable, .type: before = .name
            case .definition: before = .definer
            default: before = mark == "." ? .dot : .other
            }
        }
        endLine(stream)
        return style
    }

    private mutating func read(_ stream: inout NCodeStream) -> NCodeStreamStyle {
        switch reader {
        case .code: return code(&stream)
        case .comment: return comment(&stream)
        case .nestedComment(let depth): return nestedComment(&stream, depth)
        case .string(let quote): return string(&stream, quote)
        case .template(let isTriple): return template(&stream, isTriple)
        case .verbatim: return verbatim(&stream)
        }
    }

    private mutating func code(_ stream: inout NCodeStream) -> NCodeStreamStyle {
        guard let letter = stream.next() else {
            return .plain
        }
        switch letter {
        case "@":
            if language.isKotlin || !stream.eat("\"") {
                stream.eatWhile { $0.isWord || $0 == "$" }
                return .meta
            }
            return verbatim(&stream)
        case "*" where language.isKotlin:
            return before == .dot ? .variable : .symbol
        case "\"" where language.isKotlin:
            let isTriple = stream.match("\"\"")
            return template(&stream, isTriple)
        case "\"", "'":
            return string(&stream, letter)
        case "/" where stream.eat("*"):
            return language.isKotlin ? nestedComment(&stream, 1) : comment(&stream)
        case "/" where stream.eat("/"):
            stream.skipToEnd()
            return .comment
        case "[", "]", "{", "}", "(", ")", ",", ";", ":", ".":
            if letter == ".", let stop = language.numberEnd(stream, from: stream.spot - 1) {
                stream.spot = stop
                return .number
            }
            mark = letter
            return .plain
        default:
            break
        }
        if letter.isDigit {
            stream.spot = language.numberEnd(stream, from: stream.spot - 1) ?? stream.spot
            return .number
        }
        if Self.isOperator(letter) {
            while !stream.has("//"), !stream.has("/*"), stream.eat(Self.isOperator) {}
            return .symbol
        }
        stream.eatWhile { $0.isName || $0 == "$" }
        return word(stream.current)
    }

    private mutating func word(_ word: String) -> NCodeStreamStyle {
        if language.keywords.contains(word) {
            startsStatement = language.blockWords.contains(word)
            defines = language.defining.contains(word)
            return .keyword
        }
        if language.types.contains(word) {
            return .type
        }
        return language.atoms.contains(word) ? .atom : .variable
    }

    private static func isOperator(_ letter: NCodeLetter) -> Bool {
        switch letter {
        case "+", "-", "*", "&", "%", "=", "<", ">", "!", "?", "|", "/": true
        default: false
        }
    }
}

// MARK: Strings and comments

extension NCodeCurly {
    private mutating func string(_ stream: inout NCodeStream, _ quote: NCodeLetter) -> NCodeStreamStyle {
        reader = .string(quote: quote)
        var escaped = false
        while let letter = stream.next() {
            if letter == quote, !escaped {
                reader = .code
                return .string
            }
            escaped = !escaped && letter == "\\"
        }
        // One of Kotlin goes on over lines, one of C# only after a backslash.
        if !escaped, !language.isKotlin {
            reader = .code
        }
        return .string
    }

    private mutating func template(_ stream: inout NCodeStream, _ isTriple: Bool) -> NCodeStreamStyle {
        reader = .template(isTriple: isTriple)
        var escaped = false
        while !stream.isAtEnd {
            if isTriple ? stream.match("\"\"\"") : !escaped && stream.eat("\"") {
                reader = .code
                return .string
            }
            let letter = stream.next()
            if !escaped, letter == "$", stream.eat("{") {
                _ = stream.skip(to: "}")
            }
            escaped = !escaped && letter == "\\" && !isTriple
        }
        if !isTriple {
            reader = .code
        }
        return .string
    }

    /// Two quotes in it are one.
    private mutating func verbatim(_ stream: inout NCodeStream) -> NCodeStreamStyle {
        reader = .verbatim
        while let letter = stream.next() {
            if letter == "\"", !stream.eat("\"") {
                reader = .code
                break
            }
        }
        return .string
    }

    private mutating func comment(_ stream: inout NCodeStream) -> NCodeStreamStyle {
        reader = .comment
        var isStar = false
        while let letter = stream.next() {
            if letter == "/", isStar {
                reader = .code
                break
            }
            isStar = letter == "*"
        }
        return .comment
    }

    private mutating func nestedComment(_ stream: inout NCodeStream, _ depth: Int) -> NCodeStreamStyle {
        var depth = depth
        while depth > 0, let letter = stream.next() {
            if letter == "*", stream.eat("/") {
                depth -= 1
            } else if letter == "/", stream.eat("*") {
                depth += 1
            }
        }
        reader = depth > 0 ? .nestedComment(depth: depth) : .code
        return .comment
    }
}

// MARK: Definitions

extension NCodeCurly {
    /// `int size(`: a name after a type and before a bracket, outside of classes.
    private func isDefinition(_ stream: NCodeStream) -> Bool {
        guard scope.isTop, comesAfterType(stream, before: stream.start) else {
            return false
        }
        return stream.letter(stream.skip(from: stream.spot, while: \.isSpace)) == "("
    }

    private func comesAfterType(_ stream: NCodeStream, before place: Int) -> Bool {
        if before == .name || (typeEndsLine && stream.start == stream.indentEnd) {
            return true
        }
        var last = place - 1
        while let letter = stream.letter(last), letter.isSpace {
            last -= 1
        }
        switch stream.letter(last) {
        case "*" where last == place - 1:
            return true
        case "*", "]":
            return stream.letter(last - 1).map { !$0.isSpace } ?? false
        case ">":
            guard let middle = stream.letter(last - 1), let first = stream.letter(last - 2) else {
                return false
            }
            return middle != "-" && middle != " " && !first.isSpace
        default:
            return false
        }
    }

    /// The type of a definition may stand on the line before it.
    private mutating func endLine(_ stream: NCodeStream) {
        if language.typeFirst, stream.isAtEnd, scope.isTop {
            typeEndsLine = comesAfterType(stream, before: stream.spot)
        }
    }
}
