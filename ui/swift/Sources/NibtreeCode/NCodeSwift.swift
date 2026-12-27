/// Colors Swift the way CodeMirror's legacy mode does on the web (`mode/swift.js`).
struct NCodeSwift: NCodeStreamMode {
    /// What is open, the innermost last.
    private enum Reader {
        case string(quote: String)
        /// The code in `\(...)`, with the brackets that are open in it.
        case code(depth: Int)
        case comment
    }

    private var readers: [Reader] = []
    /// The last word was one like `let`, so the next name is a definition.
    private var defines = false

    static func paint(_ sheet: NCodeSheet, _ range: Range<Int>) {
        paint(sheet, range, NCodeSwift())
    }

    mutating func token(_ stream: inout NCodeStream) -> NCodeStreamStyle {
        let defined = defines
        defines = false
        let style: NCodeStreamStyle
        switch readers.last {
        case nil: style = code(&stream, defined)
        case .string(let quote): style = string(&stream, quote)
        case .comment: style = comment(&stream)
        case .code(let depth): style = inserted(&stream, defined, depth)
        }
        if style == .plain || style == .comment {
            defines = defined
        }
        return style
    }

    private mutating func code(_ stream: inout NCodeStream, _ defined: Bool) -> NCodeStreamStyle {
        guard !stream.eatSpace(), let letter = stream.peek else {
            return .plain
        }
        if stream.match("//") {
            stream.skipToEnd()
            return .comment
        }
        if stream.match("/*") {
            readers.append(.comment)
            return comment(&stream)
        }
        if letter == "#", let after = stream.letter(stream.spot + 1), after.isLetter {
            stream.spot = stream.skip(from: stream.spot + 1, while: \.isLetter)
            return .special
        }
        if letter == "@", let stop = nameEnd(stream, from: stream.spot + 1) {
            stream.spot = stop
            return .attribute
        }
        if let stop = numberEnd(stream) {
            stream.spot = stop
            return .number
        }
        if letter == ".", let stop = nameEnd(stream, from: stream.spot + 1) {
            stream.spot = stop
            return .property
        }
        switch letter {
        case "+", "-", "/", "*", "%", "=", "|", "&", "<", ">", "~", "^", "?", "!":
            stream.spot += 1
            return .symbol
        case ":", ";", ",", ".", "(", ")", "{", "}", "[", "]":
            stream.spot += 1
            _ = stream.match("..")
            return .punctuation
        case "\"", "'":
            let quote = letter == "'" ? "'" : stream.has("\"\"\"") ? "\"\"\"" : "\""
            stream.spot += quote.utf8.count
            readers.append(.string(quote: quote))
            return string(&stream, quote)
        default:
            break
        }
        guard let stop = nameEnd(stream, from: stream.spot) else {
            stream.spot += 1
            return .plain
        }
        stream.spot = stop
        return word(stream.current, defined)
    }

    private mutating func word(_ word: String, _ defined: Bool) -> NCodeStreamStyle {
        if Self.types.contains(word) {
            return .type
        }
        if Self.atoms.contains(word) {
            return .atom
        }
        if Self.keywords.contains(word) {
            defines = Self.defining.contains(word)
            return .keyword
        }
        return defined ? .definition : .variable
    }

    /// The code in a string, until its bracket closes.
    private mutating func inserted(
        _ stream: inout NCodeStream, _ defined: Bool, _ depth: Int
    ) -> NCodeStreamStyle {
        let index = readers.count - 1
        let style = code(&stream, defined)
        guard style == .punctuation else {
            return style
        }
        if stream.current == "(" {
            readers[index] = .code(depth: depth + 1)
        } else if stream.current == ")" {
            if depth > 0 {
                readers[index] = .code(depth: depth - 1)
            } else {
                stream.spot -= 1
                readers.removeLast()
                if case .string(let quote) = readers.last {
                    return string(&stream, quote)
                }
            }
        }
        return style
    }

    private mutating func string(_ stream: inout NCodeStream, _ quote: String) -> NCodeStreamStyle {
        var escaped = false
        while let letter = stream.peek {
            if escaped {
                stream.spot += 1
                if letter == "(" {
                    readers.append(.code(depth: 0))
                    return .string
                }
                escaped = false
            } else if stream.match(quote) {
                readers.removeLast()
                return .string
            } else {
                stream.spot += 1
                escaped = letter == "\\"
            }
        }
        if quote.utf8.count == 1 {
            readers.removeLast()
        }
        return .string
    }

    /// Comments may hold comments.
    private mutating func comment(_ stream: inout NCodeStream) -> NCodeStreamStyle {
        while let letter = stream.next() {
            if letter == "/", stream.eat("*") {
                readers.append(.comment)
            } else if letter == "*", stream.eat("/") {
                readers.removeLast()
                break
            }
        }
        return .comment
    }

    /// The end of `$0`, a name, or a name between backquotes.
    private func nameEnd(_ stream: NCodeStream, from place: Int) -> Int? {
        guard let first = stream.letter(place) else {
            return nil
        }
        if first == "$" {
            let stop = stream.skip(from: place + 1, while: \.isDigit)
            return stop > place + 1 ? stop : nil
        }
        let isQuoted = first == "`"
        let start = isQuoted ? place + 1 : place
        guard let letter = stream.letter(start), letter.isLetter || letter == "_" else {
            return nil
        }
        let stop = stream.skip(from: start) { $0.isWord || $0 == "$" }
        if isQuoted {
            return stream.letter(stop) == "`" ? stop + 1 : nil
        }
        return stop
    }
}

// MARK: Numbers and words

extension NCodeSwift {
    private func numberEnd(_ stream: NCodeStream) -> Int? {
        let start = stream.letter(stream.spot) == "-" ? stream.spot + 1 : stream.spot
        guard let first = stream.letter(start), first.isDigit else {
            return nil
        }
        if first == "0", let base = stream.letter(start + 1), let digit = stream.letter(start + 2) {
            switch base {
            case "b" where digit == "0" || digit == "1":
                return stream.skip(from: start + 2) { $0 == "0" || $0 == "1" || $0 == "_" }
            case "o" where digit.isOctal:
                return stream.skip(from: start + 2) { $0.isOctal || $0 == "_" }
            case "x" where digit.isHex:
                return hexEnd(stream, from: start + 2)
            default:
                break
            }
        }
        var stop = digits(stream, from: start)
        if stream.letter(stop) == ".", let digit = stream.letter(stop + 1), digit.isDigit {
            stop = digits(stream, from: stop + 1)
        }
        return exponentEnd(stream, from: stop, "e") ?? stop
    }

    private func hexEnd(_ stream: NCodeStream, from start: Int) -> Int {
        let whole = stream.skip(from: start) { $0.isHex || $0 == "_" }
        var stop = whole
        if stream.letter(stop) == ".", let digit = stream.letter(stop + 1), digit.isHex {
            stop = stream.skip(from: stop + 1) { $0.isHex || $0 == "_" }
        }
        // Its fraction counts only with an exponent.
        return exponentEnd(stream, from: stop, "p") ?? whole
    }

    private func exponentEnd(_ stream: NCodeStream, from start: Int, _ sign: NCodeLetter) -> Int? {
        guard let letter = stream.letter(start), letter.isEither(sign) else {
            return nil
        }
        let place = stream.letter(start + 1) == "-" ? start + 2 : start + 1
        guard let digit = stream.letter(place), digit.isDigit else {
            return nil
        }
        return digits(stream, from: place)
    }

    private func digits(_ stream: NCodeStream, from start: Int) -> Int {
        stream.skip(from: start) { $0.isDigit || $0 == "_" }
    }

    private static let keywords: Set<String> = [
        "_", "var", "let", "actor", "class", "enum", "extension", "import", "protocol", "struct", "func", "typealias",
        "associatedtype", "open", "public", "internal", "fileprivate", "private", "deinit", "init", "new", "override",
        "self", "subscript", "super", "convenience", "dynamic", "final", "indirect", "lazy", "required", "static",
        "unowned", "weak", "as", "is", "break", "case", "continue", "default", "else", "fallthrough", "for", "guard",
        "if", "in", "repeat", "switch", "where", "while", "defer", "return", "inout", "mutating", "nonmutating",
        "isolated", "nonisolated", "catch", "do", "rethrows", "throw", "throws", "async", "await", "try", "didSet",
        "get", "set", "willSet", "assignment", "associativity", "infix", "left", "none", "operator", "postfix",
        "precedence", "precedencegroup", "prefix", "right", "Any", "AnyObject", "Type", "dynamicType", "Self",
        "Protocol", "__COLUMN__", "__FILE__", "__FUNCTION__", "__LINE__",
    ]
    private static let defining: Set<String> = [
        "var", "let", "actor", "class", "enum", "extension", "import", "protocol", "struct", "func", "typealias",
        "associatedtype", "for",
    ]
    private static let atoms: Set<String> = ["true", "false", "nil", "self", "super", "_"]
    private static let types: Set<String> = [
        "Array", "Bool", "Character", "Dictionary", "Double", "Float", "Int", "Int8", "Int16", "Int32", "Int64",
        "Never", "Optional", "Set", "String", "UInt8", "UInt16", "UInt32", "UInt64", "Void",
    ]
}
