/// The expressions of C and C++.
extension NCodeCpp {
    /// One expression, up to a comma, a semicolon, a closing bracket or a colon that is no condition's. `isInList`: a
    /// `>` ends it too.
    mutating func expression(isInList: Bool = false) {
        var (conditions, afterValue) = (0, false)
        while !done {
            let next = peek()
            guard next.kind == .sign else {
                if next.kind == .word {
                    afterValue = operand(next.text, afterValue: afterValue)
                } else {
                    take()
                    afterValue = true
                }
                continue
            }
            switch next.text {
            case ",", ";", ")", "]", "}": return
            case ">" where isInList: return
            case "(":
                afterValue = afterValue ? call() : parenthesized()
            case "[":
                if afterValue {
                    enclosed { $0.expression() }
                } else {
                    lambda()
                }
                afterValue = true
            case "{":
                guard !afterValue || isAfterType else {
                    return
                }
                values()
                afterValue = true
            case ".", "->":
                take()
                member()
                afterValue = true
            case "?":
                take()
                conditions += 1
                afterValue = false
            case ":":
                guard conditions > 0 else {
                    return
                }
                take()
                conditions -= 1
                afterValue = false
            case "::":
                afterValue = operand("", afterValue: afterValue)
            case "...", "++", "--": take()
            case "*" where !afterValue, "&" where !afterValue: takeBare()
            default:
                take()
                afterValue = false
            }
        }
    }

    /// The token before was colored as a type, as in `Point{1, 2}`.
    private var isAfterType: Bool {
        at > 0 && sheet.inks[token(at - 1).range.lowerBound] == .type
    }

    private mutating func call() -> Bool {
        enclosed { code in
            if code.isNext("{") {
                code.values()
            } else {
                code.expression()
            }
            code.take(if: ",")
        }
        return true
    }

    /// What comes after a dot or an arrow.
    private mutating func member() {
        take(if: "template")
        if isNext("~"), isName(at + 1) {
            takeBare()
            take()
        } else if isName(at) {
            take(.property)
            if isNext("<"), let stop = listEnd(at), isToken(stop, "(") {
                list()
            }
        }
    }

    /// A word of an expression and what belongs to it. Whether it is a value.
    private mutating func operand(_ word: String, afterValue: Bool) -> Bool {
        switch word {
        case "new":
            take()
            if isNext("(") {
                _ = call()
            }
            type()
            pointers()
            return true
        case "sizeof", "decltype":
            take()
            if isNext("("), isType(before: closers[at]) {
                typeInParentheses()
                return true
            }
            return false
        case "delete", "throw", "co_await", "return":
            take()
            return false
        case "typename":
            if typeEnd(at) == nil {
                take()
            }
            type()
            return true
        case "operator":
            take()
            while !done, peek().kind == .sign, !isNext("(") {
                take(.symbol)
            }
            return true
        case "requires":
            take()
            parameters()
            block()
            return true
        default: break
        }
        guard isName(at) || isNext("::") else {
            let isValue = isBuiltIn(at) || ["this", "nullptr", "NULL"].contains(word)
                || NCodeCppLexer.constants.contains(word)
            take()
            return isValue
        }
        guard let end = pathEnd(at) else {
            take()
            return !word.isEmpty
        }
        // `Point{1, 2}` makes a value of a type.
        let makes = isToken(end, "{") && !afterValue && isMade(end)
        // A `<` that no call or value follows compares.
        let hasList = isToken(end - 1, ">")
        if hasList, !makes, !isCalled(end) {
            path(upTo: end)
            return true
        }
        path(last: makes ? .type : .plain)
        return true
    }

    private func isCalled(_ end: Int) -> Bool {
        isToken(end, "(") || isToken(end, "{") || isToken(end, ")") || isToken(end, ",") || isToken(end, ";")
            || isToken(end, "&&") || isToken(end, "||") || isToken(end, ">")
    }

    /// The names of a path whose `<` compares.
    private mutating func path(upTo end: Int) {
        while at < end, !isNext("<") {
            take(isNext("::", 1) ? .type : .plain)
        }
    }

    /// Whether the braces at `index` hold values: a block has no comma or closing brace right there.
    private func isMade(_ index: Int) -> Bool {
        let close = closers[index]
        return !(index + 1..<max(index + 1, close)).contains { isToken($0, ";") }
    }

    private mutating func typeInParentheses() {
        enclosed { code in
            code.type()
            code.pointers()
        }
    }

    /// A cast or an expression in parentheses. Whether it is a value.
    private mutating func parenthesized() -> Bool {
        let close = closers[at]
        if isType(before: close) {
            let next = token(close + 1)
            let isSure = isBuiltIn(close - 1) || isToken(close - 1, "*") || isQualifier(at + 1)
            let isOperand =
                [.word, .number, .string].contains(next.kind) || ["(", "{", "~", "!"].contains(next.text)
            if isOperand || (isSure && ["-", "&", "*", "+"].contains(next.text)) {
                typeInParentheses()
                return false
            }
        }
        enclosed { code in
            code.expression()
            code.take(if: ",")
        }
        return true
    }

    /// `[&, x](int a) mutable -> int { ... }`.
    private mutating func lambda() {
        enclosed { code in
            if code.isSign(["&", "="]), code.isNext(",", 1) || code.isNext("]", 1) {
                code.takeBare()
            } else {
                code.expression()
            }
            code.take(if: ",")
        }
        parameters()
        while isNext("mutable") || isNext("constexpr") || isNext("noexcept") {
            take()
        }
        if isNext("->") {
            take()
            type()
            pointers()
        }
        block()
    }
}
