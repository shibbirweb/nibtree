/// The names that C and C++ declare, with what stands around them.
extension NCodeCpp {
    enum Declared {
        case variable, member, type

        var ink: NCodeInk {
            switch self {
            case .variable: .plain
            case .member: .property
            case .type: .type
            }
        }
    }

    /// `name = value, *other;`, or one function with its body.
    mutating func declarators(_ kind: Declared) {
        while !done, !isNext(";"), !isNext("}") {
            let before = at
            if declarator(kind) {
                return
            }
            initializer()
            guard take(if: ","), at > before else {
                break
            }
        }
        take(if: ";")
    }

    /// One name with its `*`, `[]` and parameters. True after a function's body.
    private mutating func declarator(_ kind: Declared) -> Bool {
        pointers()
        take(if: "...")
        if isNext("("), isNext("*", 1) || isNext("&", 1) || isNext("&&", 1) {
            // `(*handler)`.
            enclosed { _ = $0.declarator(kind) }
        } else if isNext("[") {
            // `[key, value]`.
            enclosed { $0.take() }
            return false
        } else {
            name(kind)
        }
        while isNext("[") {
            enclosed { $0.expression() }
        }
        guard isNext("("), hasParameters else {
            return false
        }
        parameters()
        return function()
    }

    private mutating func name(_ kind: Declared) {
        if isNext("operator") {
            operation()
            return
        }
        let end = pathEnd(at) ?? at
        // Its own name last, after the spaces and classes it is in.
        let isPath = end > at + 1 || isNext("::")
        if isPath, !isToken(end, "::") {
            path(last: .plain)
            return
        }
        if isToken(end, "::") {
            path(last: .type)
            take()
            if isNext("operator") {
                operation()
                return
            }
        }
        let isFunction = isNext("(", isNext("~") ? 2 : 1) && kind != .type
        if isNext("~"), isName(at + 1) {
            take(.function)
            take(.function)
        } else if isName(at) {
            let isMethod = kind == .member && isAfterType
            take(isFunction && !isMethod && hasParameters(at + 1) ? .function : kind.ink)
        }
    }

    /// The name at hand has a type before it; a constructor has none.
    private var isAfterType: Bool {
        let last = token(at - 1)
        if last.kind == .word {
            return !Self.qualifiers.contains(last.text) || last.text == "const"
        }
        return last.kind == .sign && [">", "*", "&", "&&"].contains(last.text)
    }

    /// `operator==`, `operator()` or `operator bool`.
    private mutating func operation() {
        take()
        if isNext("("), isNext(")", 1) {
            take()
            take()
        } else if isNext("["), isNext("]", 1) {
            take()
            take()
        } else if peek().kind == .sign {
            while !done, peek().kind == .sign, !isNext("(") {
                take(.symbol)
            }
        } else if isNext("new") || isNext("delete") {
            take()
        } else {
            type()
            pointers()
        }
    }

    // MARK: Functions

    private var hasParameters: Bool { hasParameters(at) }

    /// Whether the parentheses at `index` hold parameters, not the values of a new variable.
    private func hasParameters(_ index: Int) -> Bool {
        guard isToken(index, "(") else {
            return false
        }
        let close = closers[index]
        if close == index + 1 || isToken(index + 1, "...") {
            return true
        }
        guard let end = typeEnd(index + 1) else {
            return false
        }
        let after = afterPointers(end)
        return after == close || isToken(after, ",") || isToken(after, "...") || isToken(after, "=") || isName(after)
            || isToken(after, "[") || (isToken(after, "(") && isToken(after + 1, "*"))
    }

    mutating func parameters() {
        guard isNext("(") else {
            return
        }
        let close = closers[at]
        enclosed { code in
            code.parameter(before: close)
            code.take(if: ",")
        }
    }

    /// `const std::string &name = "x"`.
    mutating func parameter(before stop: Int) {
        if take(if: "...") {
            return
        }
        guard typeEnd(at) != nil else {
            expression(isInList: true)
            return
        }
        type()
        pointers()
        take(if: "...")
        if isNext("("), isNext("*", 1) {
            enclosed { code in
                code.pointers()
                code.take()
            }
            parameters()
        } else if isName(at) {
            take()
        }
        while isNext("[") {
            enclosed { $0.expression() }
        }
        if take(if: "=") {
            expression(isInList: at < stop)
        }
    }

    /// What comes after the parameters. True when a body ends it.
    private mutating func function() -> Bool {
        while !done {
            if isNext("noexcept") || isNext("throw") {
                take()
                if isNext("(") {
                    enclosed { $0.expression() }
                }
            } else if isNext("->") {
                take(.symbol)
                type()
                pointers()
            } else if isNext("&") || isNext("&&") {
                takeBare()
            } else if isNext("requires") {
                take()
                expression(isInList: true)
            } else if isQualifier(at) || isNext("override") || isNext("final") {
                take()
            } else {
                break
            }
        }
        if isNext(":") {
            take()
            members()
        }
        if isNext("{") {
            block()
            return true
        }
        return false
    }

    /// `: x(1), y{2}` before a constructor's body.
    private mutating func members() {
        while isName(at) || isNext("::") {
            path(last: .property)
            if isNext("(") || isNext("{") {
                enclosed { code in
                    code.expression()
                    code.take(if: ",")
                }
            }
            take(if: "...")
            guard take(if: ",") else {
                return
            }
        }
    }

    /// `= value`, `(value)`, `{value}` or a field's `: 4`.
    private mutating func initializer() {
        if isNext("(") || isNext("{") {
            values()
        } else if take(if: "=") || take(if: ":") {
            _ = take(if: "default") || take(if: "delete")
            expression()
        }
        if isNext("=") {
            initializer()
        }
    }

    /// Values with commas between them, in their brackets.
    mutating func values() {
        enclosed { code in
            if code.isNext("{") {
                code.values()
            } else if code.isNext("."), code.isName(code.at + 1) {
                // `.x = 1`.
                code.take()
                code.take(.property)
            } else {
                code.expression()
            }
            _ = code.take(if: ",") || code.take(if: "=")
        }
    }

    /// A name with the spaces and classes it is in, which have the color of types; the last one is `last`.
    mutating func path(last: NCodeInk) {
        while !done {
            if isNext("::") {
                take()
            } else if isName(at) {
                let isLast = !isNext("::", 1) && !(isNext("<", 1) && isToken(listEnd(at + 1) ?? at, "::"))
                take(isLast ? last : .type)
                if isNext("<"), listEnd(at) != nil {
                    list()
                }
                if isLast || !isName(at + 1) {
                    return
                }
            } else {
                return
            }
        }
    }
}
