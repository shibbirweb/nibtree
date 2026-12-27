/// Colors shell scripts the way CodeMirror's legacy mode does on the web (`mode/shell.js`).
struct NCodeShell: NCodeStreamMode {
    /// What is open, the innermost last.
    private enum Reader {
        /// Text up to `close`. With `(` and `{` as its quote it may hold more of the same.
        case text(quote: NCodeLetter, close: NCodeLetter, style: NCodeStreamStyle)
        /// Right before the quote of a string.
        case stringStart
        case dollar
        case heredoc(end: String)
    }

    private var readers: [Reader] = []

    static func paint(_ sheet: NCodeSheet, _ range: Range<Int>) {
        paint(sheet, range, NCodeShell())
    }

    mutating func token(_ stream: inout NCodeStream) -> NCodeStreamStyle {
        // Each of them may leave the token to the one that is innermost then.
        while true {
            let style: NCodeStreamStyle?
            switch readers.last {
            case nil: style = code(&stream)
            case .text(let quote, let close, let own): style = text(&stream, quote, close) ? nil : own
            case .stringStart:
                readers[readers.count - 1] = Self.text(stream.next() ?? "\"")
                style = nil
            case .dollar: style = dollar(&stream)
            case .heredoc(let end): style = heredoc(&stream, end)
            }
            if let style {
                return style
            }
        }
    }

    private static func text(_ quote: NCodeLetter) -> Reader {
        switch quote {
        case "(": .text(quote: quote, close: ")", style: .plain)
        case "{": .text(quote: quote, close: "}", style: .definition)
        case "`": .text(quote: quote, close: quote, style: .plain)
        default: .text(quote: quote, close: quote, style: .string)
        }
    }

    private mutating func code(_ stream: inout NCodeStream) -> NCodeStreamStyle? {
        if stream.eatSpace() {
            return .plain
        }
        let isAtStart = stream.isAtStart
        guard let letter = stream.next() else {
            return .plain
        }
        switch letter {
        case "\\":
            _ = stream.next()
            return .plain
        case "'", "\"", "`":
            readers.append(Self.text(letter))
            return nil
        case "#":
            let isProgram = isAtStart && stream.peek == "!"
            stream.skipToEnd()
            return isProgram ? .meta : .comment
        case "$":
            readers.append(.dollar)
            return nil
        case "+", "=":
            return .symbol
        case "-":
            _ = stream.eat("-")
            stream.eatWhile(\.isWord)
            return .attribute
        case "<":
            if stream.match("<<") {
                return .symbol
            }
            if stream.eat("<") {
                readers.append(.heredoc(end: heredocEnd(&stream)))
                return .string
            }
        default:
            break
        }
        if letter.isDigit {
            stream.eatWhile(\.isDigit)
            if stream.peek?.isWord != true {
                return .number
            }
        }
        stream.eatWhile { $0.isWord || $0 == "-" }
        let word = stream.current
        if stream.peek == "=", (stream.start..<stream.spot).contains(where: { stream.letter($0)?.isWord == true }) {
            return .definition
        }
        return Self.atoms.contains(word) ? .atom : Self.keywords.contains(word) ? .keyword : .plain
    }

    /// Reads text up to its end, a string in it or a `$`. True when it ends before all of the token is read.
    private mutating func text(
        _ stream: inout NCodeStream, _ quote: NCodeLetter, _ close: NCodeLetter
    ) -> Bool {
        var escaped = false
        while let letter = stream.next() {
            if !escaped {
                if letter == close {
                    readers.removeLast()
                    return false
                }
                if letter == "$", quote != "'", stream.peek != close {
                    stream.spot -= 1
                    readers.append(.dollar)
                    return false
                }
                if letter == quote {
                    readers.append(Self.text(quote))
                    return true
                }
                if letter == "'" || letter == "\"", quote != "'", quote != "\"" {
                    stream.spot -= 1
                    readers.append(.stringStart)
                    return false
                }
            }
            escaped = !escaped && letter == "\\"
        }
        return false
    }

    /// A variable, or the start of `${` and `$(`.
    private mutating func dollar(_ stream: inout NCodeStream) -> NCodeStreamStyle? {
        if readers.count > 1 {
            _ = stream.eat("$")
        }
        let letter = stream.next()
        switch letter {
        case "'", "\"", "(", "{":
            readers[readers.count - 1] = Self.text(letter ?? "\"")
            return nil
        default:
            if letter?.isDigit != true {
                stream.eatWhile(\.isWord)
            }
            readers.removeLast()
            return .definition
        }
    }

    private mutating func heredoc(_ stream: inout NCodeStream, _ end: String) -> NCodeStreamStyle {
        if stream.isAtStart, stream.end - stream.begin == end.utf16.count,
            stream.sheet.string(stream.begin..<stream.end) == end
        {
            readers.removeLast()
        }
        stream.skipToEnd()
        return .string
    }

    /// The word after `<<` that ends the text; empty for none, and then the text never ends.
    private func heredocEnd(_ stream: inout NCodeStream) -> String {
        func isQuote(_ letter: NCodeLetter?) -> Bool { letter == "'" || letter == "\"" }
        _ = stream.eat("-")
        stream.eatSpace()
        let start = stream.spot
        if isQuote(stream.peek) {
            let stop = stream.skip(from: start + 1) { !isQuote($0) }
            if stop < stream.end {
                stream.spot = stop + 1
                return stream.sheet.string(start + 1..<stop)
            }
        }
        stream.eatWhile { !isQuote($0) && !$0.isSpace }
        return stream.sheet.string(start..<stream.spot)
    }
}

extension NCodeShell {
    private static let atoms: Set<String> = ["true", "false"]
    /// The web names commands such as `cat` too, without a color.
    private static let keywords: Set<String> = [
        "if", "then", "do", "else", "elif", "while", "until", "for", "in", "esac", "fi", "fin", "fil", "done", "exit",
        "set", "unset", "export", "function",
    ]
}
