/// Colors C and C++ the way CodeMirror does on the web. The lexer inks keywords, literals and operators; this finds the
/// functions, the types and the members, as the web's parser does. Where C++ itself is unclear without knowing the
/// names, this takes what the web takes.
struct NCodeCpp: NCodeReader {
    /// What may stand before and after the type of a declaration.
    static let qualifiers: Set<String> = [
        "extern", "static", "register", "inline", "thread_local", "const", "volatile", "restrict", "_Atomic",
        "mutable", "constexpr", "constinit", "consteval", "virtual", "explicit", "friend", "typedef",
    ]

    let sheet: NCodeSheet
    let tokens: [NCodeToken]
    let closers: [Int]
    var at = 0
    var depth = 0

    static func paint(_ sheet: NCodeSheet, _ range: Range<Int>) {
        let tokens = NCodeCppLexer(sheet: sheet, range: range).base.tokens
        var code = NCodeCpp(sheet: sheet, tokens: tokens, closers: NCodeToken.closers(of: tokens))
        while !code.done {
            let before = code.at
            code.item(inClass: false)
            if code.at == before {
                code.take()
            }
        }
    }

    // MARK: Names

    /// A name, not a keyword or a type of the language.
    func isName(_ index: Int) -> Bool {
        let token = token(index)
        return token.kind == .word && !NCodeCppLexer.keywords.contains(token.text) && !isBuiltIn(index)
            && !NCodeCppLexer.constants.contains(token.text)
    }

    func isBuiltIn(_ index: Int) -> Bool {
        let token = token(index)
        return token.kind == .word
            && (NCodeCppLexer.primitives.contains(token.text) || NCodeCppLexer.sizes.contains(token.text))
    }

    func isQualifier(_ index: Int) -> Bool {
        token(index).kind == .word && Self.qualifiers.contains(token(index).text)
    }

    // MARK: Where a type ends

    /// Where the type that could start at `index` ends, without its `*` and `&`; nil when none does.
    func typeEnd(_ index: Int) -> Int? {
        var stop = index
        while isQualifier(stop) {
            stop += 1
        }
        if ["struct", "class", "union", "enum", "typename"].contains(token(stop).text) {
            stop += 1
        }
        if isBuiltIn(stop) {
            while isBuiltIn(stop) {
                stop += 1
            }
        } else if isToken(stop, "auto") {
            stop += 1
        } else if isToken(stop, "decltype"), isToken(stop + 1, "(") {
            stop = closers[stop + 1] + 1
        } else {
            guard let end = pathEnd(stop) else {
                return nil
            }
            stop = end
        }
        while isToken(stop, "const") || isToken(stop, "volatile") {
            stop += 1
        }
        return stop
    }

    /// Where `std::map<int, char>::iterator` ends.
    func pathEnd(_ index: Int) -> Int? {
        var stop = isToken(index, "::") ? index + 1 : index
        while isName(stop) {
            stop += 1
            if isToken(stop, "<"), let close = listEnd(stop) {
                stop = close
            }
            guard isToken(stop, "::"), isName(stop + 1) else {
                return stop
            }
            stop += 1
        }
        return nil
    }

    /// After the `>` that closes the list of a template at `index`; nil when the `<` compares.
    func listEnd(_ index: Int) -> Int? {
        var (stop, open) = (index, 0)
        while stop < tokens.count {
            let token = tokens[stop]
            guard token.kind == .sign else {
                stop += 1
                continue
            }
            switch token.text {
            case "<": open += 1
            case ">":
                open -= 1
                if open == 0 {
                    return stop + 1
                }
            case "(", "[": stop = closers[stop]
            case ";", "{", "}", ")", "]", "&&", "||", "<<": return nil
            default: break
            }
            stop += 1
        }
        return nil
    }

    /// After `*`, `&` and their `const`.
    func afterPointers(_ index: Int) -> Int {
        var stop = index
        while isToken(stop, "*") || isToken(stop, "&") || isToken(stop, "&&") || isToken(stop, "const") {
            stop += 1
        }
        return stop
    }

    // MARK: Types

    /// The type at hand, when one is here. Its `*` and `&` belong to the names after it.
    mutating func type() {
        guard let stop = typeEnd(at) else {
            return
        }
        while at < stop, !done {
            if isName(at) {
                take(.type)
            } else if isNext("<") {
                list()
            } else if isNext("(") {
                enclosed { $0.expression() }
            } else {
                take()
            }
        }
    }

    /// `*`, `&` and `&&` that are no operators.
    mutating func pointers() {
        while !done, isSign(["*", "&", "&&"]) || isNext("const") || isNext("volatile") {
            if peek().kind == .sign {
                takeBare()
            } else {
                take()
            }
        }
    }

    /// `<int, std::vector<char>, 4>`: types and values.
    mutating func list() {
        guard let stop = listEnd(at), depth < 100 else {
            take()
            return
        }
        depth += 1
        takeBare()
        while at < stop - 1, !done {
            let before = at
            descriptor(before: stop - 1)
            take(if: "...")
            take(if: ",")
            if at == before {
                take()
            }
        }
        takeBare()
        depth -= 1
    }

    /// A type with its `*`, or a value, in a list or in parentheses.
    mutating func descriptor(before stop: Int) {
        if let end = typeEnd(at) {
            let after = afterPointers(end)
            if after >= stop || isToken(after, ",") || isToken(after, "...") {
                type()
                pointers()
                return
            }
            if isToken(after, "(") {
                // `void(int)` in a `std::function`.
                type()
                pointers()
                parameters()
                return
            }
        }
        expression(isInList: true)
    }

    /// Whether a type is all there is up to `close`: `(const char *)`.
    func isType(before close: Int) -> Bool {
        guard let end = typeEnd(at + 1) else {
            return false
        }
        return afterPointers(end) == close
    }
}
