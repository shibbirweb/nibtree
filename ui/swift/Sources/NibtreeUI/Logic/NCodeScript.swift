/// Colors JavaScript and TypeScript the way CodeMirror's parser and `classHighlighter` do on the web: a name's
/// color depends on what it is (declared, a member, a type). It reads the code like a parser but never fails: what it
/// does not understand stays plain, and every bracket ends where its closer is.
///
/// This file holds the token helpers; expressions, statements, members and types are in the files beside it.
struct NCodeScript {
    /// Brackets nested deeper than this stay plain, so odd code cannot use up the stack.
    private static let deepest = 100

    let sheet: NCodeSheet
    let tokens: [NCodeToken]
    /// For each opening bracket, its closer's index, or the token count when nothing closes it.
    let closers: [Int]
    /// TypeScript, not JavaScript.
    let typed: Bool
    var at = 0
    private var depth = 0

    static func paint(_ sheet: NCodeSheet, _ range: Range<Int>, typed: Bool) {
        var script = NCodeScript(sheet: sheet, tokens: NCodeScriptLexer.tokens(sheet, range), typed: typed)
        while !script.done {
            let before = script.at
            script.statement()
            if script.at == before {
                script.take()
            }
        }
    }

    private init(sheet: NCodeSheet, tokens: [NCodeToken], typed: Bool) {
        self.sheet = sheet
        self.tokens = tokens
        self.typed = typed
        var closers = Array(repeating: tokens.count, count: tokens.count)
        var open: [(index: Int, closer: String)] = []
        for (index, token) in tokens.enumerated() where token.kind == .sign {
            switch token.text {
            case "(": open.append((index, ")"))
            case "[": open.append((index, "]"))
            case "{", "${": open.append((index, "}"))
            case ")", "]", "}":
                // A closer also ends what was left open inside its own brackets.
                if let match = open.lastIndex(where: { $0.closer == token.text }) {
                    for inner in open[match...] {
                        closers[inner.index] = index
                    }
                    open.removeSubrange(match...)
                }
            default: break
            }
        }
        self.closers = closers
    }

    // MARK: Tokens

    var done: Bool { at >= tokens.count }

    func peek(_ offset: Int = 0) -> NCodeToken {
        tokens.indices.contains(at + offset) ? tokens[at + offset] : .end
    }

    func isNext(_ text: String, _ offset: Int = 0) -> Bool {
        let token = peek(offset)
        return (token.kind == .sign || token.kind == .word) && token.text == text
    }

    /// A word on the same line as the token before it.
    func isWord(_ offset: Int) -> Bool {
        let token = peek(offset)
        return token.kind == .word && !token.afterNewline
    }

    /// Steps over the token at hand and colors it; literals already have their ink.
    mutating func take(_ ink: NCodeInk = .plain) {
        if done {
            return
        }
        if ink != .plain {
            sheet.mark(tokens[at].range, ink)
        }
        at += 1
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

    /// Everything inside the bracket at hand, `item` by `item`, and its closer. What an item leaves is skipped.
    mutating func enclosed(_ item: (inout NCodeScript) -> Void) {
        within(closers[at], item)
    }

    /// Steps over the token at hand, then runs `item` until the token at `close`, which it steps over too.
    mutating func within(_ close: Int, _ item: (inout NCodeScript) -> Void) {
        at += 1
        if depth < Self.deepest {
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

    /// A template's text and what is inside its `${}`: expressions, or types in a type.
    mutating func template(types: Bool = false) {
        take()
        while isNext("${") {
            enclosed { script in
                if types {
                    script.type()
                } else {
                    script.expression(commas: true)
                }
            }
            if peek().kind == .template {
                take()
            }
        }
    }
}
