// The tokens of Ruby, and the texts in it.

extension NCodeRuby {
    mutating func code(_ stream: inout NCodeStream) -> NCodeStreamStyle {
        if stream.isAtStart, stream.match("=begin"), stream.isAtEnd {
            readers.append(.comment)
            return .comment
        }
        guard !stream.eatSpace(), let letter = stream.next() else {
            return .plain
        }
        switch letter {
        case "`", "\"":
            return open(&stream, NCodeRubyText(close: letter, style: .string, holdsCode: true))
        case "'":
            return open(&stream, NCodeRubyText(close: letter, style: .string, holdsCode: false))
        case "/":
            guard startsPattern(stream) else {
                return .symbol
            }
            return open(&stream, NCodeRubyText(close: letter, style: .string, holdsCode: true))
        case "%":
            return percent(&stream)
        case "#":
            stream.skipToEnd()
            return .comment
        case "<":
            if let end = heredocEnd(&stream) {
                readers.append(.heredoc(end: end))
                stream.eatSpace()
                if stream.match(end) {
                    readers.removeLast()
                } else {
                    stream.skipToEnd()
                }
                return .string
            }
            return symbol(&stream, letter)
        case "?":
            return character(&stream)
        case ":":
            return name(&stream)
        case "@":
            return field(&stream)
        case "$":
            global(&stream)
            return .special
        case "|" where isBar, "(", ")", "[", "]", "{", "}", "\\", ";":
            mark = letter
            return .plain
        case "-" where stream.eat(">"):
            return .symbol
        case "=", "+", "-", "*", ".", "^", ">", "~", "|":
            return symbol(&stream, letter)
        default:
            break
        }
        if letter.isDigit {
            number(&stream, letter)
            return .number
        }
        guard letter.isName else {
            return .plain
        }
        stream.eatWhile(\.isName)
        _ = stream.eat { $0 == "?" || $0 == "!" }
        return stream.eat(":") ? .atom : .variable
    }

    private mutating func symbol(_ stream: inout NCodeStream, _ letter: NCodeLetter) -> NCodeStreamStyle {
        let isLonger = stream.eatWhile { letter in
            switch letter {
            case "=", "+", "-", "/", "*", ":", ".", "^", "%", "<", ">", "~", "|": true
            default: false
            }
        }
        if letter == ".", !isLonger {
            mark = "."
        }
        return .symbol
    }

    private func number(_ stream: inout NCodeStream, _ first: NCodeLetter) {
        if first != "0" {
            stream.eatWhile { $0.isDigit || $0 == "_" }
            if stream.peek == ".", let digit = stream.letter(stream.spot + 1), digit.isDigit || digit == "_" {
                stream.spot += 1
                stream.eatWhile { $0.isDigit || $0 == "_" }
            }
            guard let letter = stream.peek, letter.isEither("e") else {
                return
            }
            let sign = stream.letter(stream.spot + 1)
            let digits = sign == "+" || sign == "-" ? stream.spot + 2 : stream.spot + 1
            let stop = stream.skip(from: digits) { $0.isDigit || $0 == "_" }
            stream.spot = stop > digits ? stop : stream.spot
        } else if stream.eat("x") {
            stream.eatWhile(\.isHex)
        } else if stream.eat("b") {
            stream.eatWhile { $0 == "0" || $0 == "1" }
        } else if stream.eat(".") {
            // The web takes one letter here, whatever it is.
            _ = stream.next()
        } else {
            stream.eatWhile(\.isOctal)
        }
    }

    /// `?a`, a string of one letter.
    private func character(_ stream: inout NCodeStream) -> NCodeStreamStyle {
        while stream.match("\\C-") || stream.match("\\M-") {}
        if stream.eat("\\") {
            stream.eatWhile(\.isWord)
        } else {
            _ = stream.next()
        }
        return .string
    }

    /// `:name`, `:"a name"` or `:+`.
    private mutating func name(_ stream: inout NCodeStream) -> NCodeStreamStyle {
        if stream.eat("'") {
            return open(&stream, NCodeRubyText(close: "'", style: .atom, holdsCode: false))
        }
        if stream.eat("\"") {
            return open(&stream, NCodeRubyText(close: "\"", style: .atom, holdsCode: true))
        }
        if stream.eat({ $0 == "<" || $0 == ">" }) {
            _ = stream.eat { $0 == "<" || $0 == ">" }
            return .atom
        }
        switch stream.peek {
        case "+", "-", "*", "/", "&", "|", ":", "!":
            stream.spot += 1
            return .atom
        default:
            break
        }
        guard stream.eat({ ($0.isName && !$0.isDigit) || $0 == "$" || $0 == "@" }) else {
            return .symbol
        }
        stream.eatWhile { $0.isName || $0 == "$" }
        _ = stream.eat { $0 == "?" || $0 == "!" || $0 == "=" }
        return .atom
    }

    /// `@name` or `@@name`.
    private func field(_ stream: inout NCodeStream) -> NCodeStreamStyle {
        let start = stream.peek == "@" ? stream.spot + 1 : stream.spot
        guard let letter = stream.letter(start), letter.isName, !letter.isDigit else {
            return .plain
        }
        stream.spot = start + 1
        _ = stream.eat("@")
        stream.eatWhile(\.isName)
        return .property
    }

    /// `$name`, `$1` or `$!`.
    private func global(_ stream: inout NCodeStream) {
        if stream.eat({ $0.isLetter || $0 == "_" }) {
            stream.eatWhile(\.isWord)
        } else if stream.eat(\.isDigit) {
            _ = stream.eat(\.isDigit)
        } else {
            _ = stream.next()
        }
    }

    /// The word that ends the text after `<<~` or `<<-`. The web knows neither `<<WORD` nor code after the word.
    private func heredocEnd(_ stream: inout NCodeStream) -> String? {
        func isQuote(_ letter: NCodeLetter?) -> Bool { letter == "`" || letter == "\"" || letter == "'" }
        guard stream.has("<-") || stream.has("<~") else {
            return nil
        }
        let start = isQuote(stream.letter(stream.spot + 2)) ? stream.spot + 3 : stream.spot + 2
        guard let first = stream.letter(start), first.isLetter || first == "_" || first == "?" else {
            return nil
        }
        let end = stream.skip(from: start + 1, while: \.isWord)
        var stop = isQuote(stream.letter(end)) ? end + 1 : end
        if stop < stream.end {
            guard stream.letter(stop) == ";" else {
                return nil
            }
            stop += 1
        }
        stream.spot = stop
        return stream.sheet.string(start..<end)
    }
}

// MARK: Texts

extension NCodeRuby {
    private mutating func open(_ stream: inout NCodeStream, _ text: NCodeRubyText) -> NCodeStreamStyle {
        readers.append(.text(text))
        return self.text(&stream, text)
    }

    mutating func text(_ stream: inout NCodeStream, _ text: NCodeRubyText) -> NCodeStreamStyle {
        if blocks[blocks.count - 1] == nil {
            blocks.removeLast()
            _ = stream.eat("}")
        }
        var escaped = false
        while let letter = stream.next() {
            if letter == text.close, text.isRaw || !escaped {
                readers.removeLast()
                break
            }
            if text.holdsCode, letter == "#", !escaped {
                if stream.eat("{") {
                    if text.close == "}" {
                        blocks.append(nil)
                    }
                    readers.append(.inserted(depth: 1))
                    break
                }
                if stream.peek == "@" || stream.peek == "$" {
                    readers.append(.insertedOnce(isRead: false))
                    break
                }
            }
            escaped = !escaped && letter == "\\"
        }
        return text.style
    }

    /// `%w[...]` and its like.
    private mutating func percent(_ stream: inout NCodeStream) -> NCodeStreamStyle {
        var style = NCodeStreamStyle.string
        var holdsCode = true
        if stream.eat("s") {
            style = .atom
        } else if !stream.eat({ $0 == "W" || $0 == "Q" || $0 == "r" }) {
            holdsCode = !stream.eat { $0 == "w" || $0 == "x" || $0 == "q" }
        }
        guard let first = stream.peek, !first.isWord, !first.isSpace, first != "=" else {
            return .symbol
        }
        stream.spot += 1
        let close: NCodeLetter =
            switch first {
            case "[": "]"
            case "{": "}"
            case "(": ")"
            default: first
            }
        return open(&stream, NCodeRubyText(close: close, style: style, holdsCode: holdsCode, isRaw: true))
    }

    /// Whether the `/` before the line's place starts a pattern: another one ends it, outside of brackets.
    private func startsPattern(_ stream: NCodeStream) -> Bool {
        var depth = 0
        var escaped = false
        var place = stream.spot
        while let letter = stream.letter(place) {
            place += 1
            if escaped {
                escaped = false
                continue
            }
            switch letter {
            case "[", "{", "(":
                depth += 1
            case "]", "}", ")":
                depth -= 1
                if depth < 0 {
                    return false
                }
            case "/" where depth == 0:
                return true
            default:
                escaped = letter == "\\"
            }
        }
        return false
    }
}
