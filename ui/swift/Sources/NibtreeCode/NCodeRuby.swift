/// Colors Ruby the way CodeMirror's legacy mode does on the web (`mode/ruby.js`).
struct NCodeRuby: NCodeStreamMode {
    /// What is open, the innermost last. The code around everything is not in it.
    enum Reader {
        case text(NCodeRubyText)
        /// The code in `#{...}`, with the braces that are open in it, its own included.
        case inserted(depth: Int)
        /// The one token after `#` in `"#@name"`.
        case insertedOnce(isRead: Bool)
        case heredoc(end: String)
        case comment
    }

    /// The token before, as far as it matters.
    private enum Last {
        case other, dot, brace, doWord, definer
    }

    var readers: [Reader] = []
    /// How far the lines of the open brackets and blocks start from the left; nil for the pause of a text whose
    /// inserted code ends with the letter that ends the text.
    var blocks: [Int?] = [-1]
    private var last = Last.other
    /// Between the bars of a block's names.
    private var isNameList = false
    private var indentation = 0
    /// The bracket or mark of the token under way.
    var mark: NCodeLetter?

    static func paint(_ sheet: NCodeSheet, _ range: Range<Int>) {
        paint(sheet, range, NCodeRuby())
    }

    mutating func token(_ stream: inout NCodeStream) -> NCodeStreamStyle {
        mark = nil
        if stream.isAtStart {
            indentation = stream.indentation
        }
        var style = read(&stream)
        var opens = mark == "(" || mark == "[" || mark == "{"
        var closes = mark == ")" || mark == "]" || mark == "}"
        var now = mark == "." ? Last.dot : mark == "{" ? .brace : .other
        if style == .variable {
            let word = stream.current
            style = self.style(of: word)
            if style == .keyword {
                now = word == "do" ? .doWord : word == "def" || word == "class" ? .definer : .other
                if Self.opening.contains(word) {
                    opens = true
                } else if word == "end" {
                    closes = true
                } else if word == "if" || word == "unless" {
                    opens = stream.start == stream.indentEnd
                } else if word == "do", let block = blocks[blocks.count - 1] {
                    opens = block < indentation
                }
            }
        }
        if mark != nil || (style != .plain && style != .comment) {
            last = now
        }
        if mark == "|" {
            isNameList.toggle()
        }
        if opens {
            blocks.append(indentation)
        } else if closes, blocks.count > 1 {
            blocks.removeLast()
        }
        return style
    }

    private func style(of word: String) -> NCodeStreamStyle {
        if last == .dot {
            return .property
        }
        if Self.keywords.contains(word) {
            return .keyword
        }
        if word.utf16.first.map({ NCodeLetter($0).isUpper }) == true {
            return .tag
        }
        return last == .definer || isNameList ? .definition : .variable
    }

    private mutating func read(_ stream: inout NCodeStream) -> NCodeStreamStyle {
        guard let reader = readers.last else {
            return code(&stream)
        }
        let index = readers.count - 1
        switch reader {
        case .text(let text):
            return self.text(&stream, text)
        case .inserted(let depth):
            if stream.peek == "}" {
                if depth == 1 {
                    readers.removeLast()
                    return read(&stream)
                }
                readers[index] = .inserted(depth: depth - 1)
            } else if stream.peek == "{" {
                readers[index] = .inserted(depth: depth + 1)
            }
            return code(&stream)
        case .insertedOnce(let isRead):
            if isRead {
                readers.removeLast()
                return read(&stream)
            }
            readers[index] = .insertedOnce(isRead: true)
            return code(&stream)
        case .heredoc(let end):
            stream.eatSpace()
            if stream.match(end) {
                readers.removeLast()
            } else {
                stream.skipToEnd()
            }
            return .string
        case .comment:
            if stream.isAtStart, stream.match("=end"), stream.isAtEnd {
                readers.removeLast()
            }
            stream.skipToEnd()
            return .comment
        }
    }

    /// Whether `|` starts or ends the names of a block.
    var isBar: Bool { isNameList || last == .brace || last == .doWord }

    private static let keywords: Set<String> = [
        "alias", "and", "BEGIN", "begin", "break", "case", "class", "def", "defined?", "do", "else", "elsif", "END",
        "end", "ensure", "false", "for", "if", "in", "module", "next", "not", "or", "redo", "rescue", "retry", "return",
        "self", "super", "then", "true", "undef", "unless", "until", "when", "while", "yield", "nil", "raise", "throw",
        "catch", "fail", "loop", "callcc", "caller", "lambda", "proc", "public", "protected", "private", "require",
        "load", "require_relative", "extend", "autoload", "__END__", "__FILE__", "__LINE__", "__dir__",
    ]
    private static let opening: Set<String> = [
        "def", "class", "case", "for", "while", "until", "module", "catch", "loop", "proc", "begin",
    ]
}

/// A quoted text of Ruby: `"..."`, `/.../` or `%w[...]`.
struct NCodeRubyText {
    let close: NCodeLetter
    let style: NCodeStreamStyle
    /// `#{...}` in it is code.
    let holdsCode: Bool
    /// A backslash does not hide the end.
    var isRaw = false
}
