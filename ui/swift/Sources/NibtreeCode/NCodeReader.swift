/// One word, literal or sign of a language that is read token by token.
struct NCodeToken: Sendable {
    enum Kind: Sendable {
        case word, number, string, template, regexp, sign, privateName, variable, end
    }

    let kind: Kind
    /// Words and signs only: the parser compares them.
    let text: String
    let range: Range<Int>
    let afterNewline: Bool

    static let end = NCodeToken(kind: .end, text: "", range: 0..<0, afterNewline: true)

    /// For each opening bracket, its closer's index, or the token count when nothing closes it.
    static func closers(of tokens: [NCodeToken]) -> [Int] {
        var closers = Array(repeating: tokens.count, count: tokens.count)
        var open: [(index: Int, closer: String)] = []
        // How many wait for each closer: one that nothing waits for must not look through all that are open.
        var waiting: [String: Int] = [:]
        for (index, token) in tokens.enumerated() where token.kind == .sign {
            switch token.text {
            case "(", "[", "#[", "{", "${":
                let closer = token.text == "(" ? ")" : token.text.hasSuffix("[") ? "]" : "}"
                open.append((index, closer))
                waiting[closer, default: 0] += 1
            case ")", "]", "}":
                // A closer also ends what was left open inside its own brackets.
                if waiting[token.text, default: 0] > 0,
                    let match = open.lastIndex(where: { $0.closer == token.text })
                {
                    for inner in open[match...] {
                        closers[inner.index] = index
                        waiting[inner.closer, default: 0] -= 1
                    }
                    open.removeSubrange(match...)
                }
            default: break
            }
        }
        return closers
    }
}

/// Reads a language token by token, like a parser that never fails: what it does not understand keeps the ink it has,
/// and every bracket ends where its closer is.
protocol NCodeReader {
    var sheet: NCodeSheet { get }
    var tokens: [NCodeToken] { get }
    /// `NCodeToken.closers(of:)` of the tokens.
    var closers: [Int] { get }
    var at: Int { get set }
    /// How many brackets are being read. Deeper than a hundred they stay as they are, so odd code cannot use up the
    /// stack.
    var depth: Int { get set }
}

extension NCodeReader {
    var done: Bool { at >= tokens.count }

    func peek(_ offset: Int = 0) -> NCodeToken { token(at + offset) }

    func token(_ index: Int) -> NCodeToken {
        tokens.indices.contains(index) ? tokens[index] : .end
    }

    func isNext(_ text: String, _ offset: Int = 0) -> Bool { isToken(at + offset, text) }

    func isToken(_ index: Int, _ text: String) -> Bool {
        let token = token(index)
        return (token.kind == .sign || token.kind == .word) && token.text == text
    }

    /// Whether the token at hand is one of these signs.
    func isSign(_ signs: Set<String>) -> Bool {
        let token = peek()
        return token.kind == .sign && signs.contains(token.text)
    }

    /// A word on the same line as the token before it.
    func isWord(_ offset: Int) -> Bool {
        let token = peek(offset)
        return token.kind == .word && !token.afterNewline
    }

    /// Steps over the token at hand and colors it; without an ink it keeps the one it has.
    mutating func take(_ ink: NCodeInk = .plain) {
        if done {
            return
        }
        if ink != .plain {
            sheet.mark(tokens[at].range, ink)
        }
        at += 1
    }

    /// Steps over the token at hand and takes its color away.
    mutating func takeBare() {
        if !done {
            sheet.mark(tokens[at].range, .plain)
            at += 1
        }
    }

    /// Steps over the token at hand when it is `text`, and says whether it was.
    @discardableResult
    mutating func take(if text: String, _ ink: NCodeInk = .plain) -> Bool {
        if isNext(text) {
            take(ink)
            return true
        }
        return false
    }

    /// The same, and takes its color away.
    mutating func takeBare(if text: String) -> Bool {
        if isNext(text) {
            takeBare()
            return true
        }
        return false
    }

    /// Everything inside the bracket at hand, `item` by `item`, and its closer. What an item leaves is skipped.
    mutating func enclosed(_ item: (inout Self) -> Void) {
        within(done ? at : closers[at], item)
    }

    /// Steps over the token at hand, then runs `item` until the token at `close`, which it steps over too.
    mutating func within(_ close: Int, _ item: (inout Self) -> Void) {
        at += 1
        if depth < 100 {
            depth += 1
            while at < close, !done {
                let before = at
                item(&self)
                if at == before {
                    at += 1
                }
            }
            depth -= 1
        }
        at = max(at, min(close + 1, tokens.count))
    }
}
