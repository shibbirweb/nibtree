/// A script's classes and objects, and the patterns and parameters that declare its names.
extension NCodeScript {
    // MARK: Classes and objects

    mutating func classLike(declared: Bool) {
        take(.keyword)
        if peek().kind == .word, !isNext("extends"), !isNext("implements") {
            take(declared ? .type : .function)
        }
        if isNext("<") {
            typeParameters()
        }
        if take(if: "extends", .keyword) {
            expression()
        }
        if take(if: "implements", .keyword) {
            typeList()
        }
        if isNext("{") {
            enclosed { $0.classMember() }
        }
    }

    /// Whether the token after a word such as `get` or `static` is a member's name, so the word is a modifier.
    private var modifiesMember: Bool {
        switch peek(1).kind {
        case .word, .string, .number, .privateName: true
        case .sign: isNext("[", 1) || isNext("*", 1)
        case .template, .regexp, .variable, .end: false
        }
    }

    private static let modifiers: Set<String> = ["static", "get", "set", "async", "accessor"]
    private static let typedModifiers: Set<String> = [
        "public", "private", "protected", "readonly", "abstract", "override", "declare",
    ]

    /// A member's modifier, name or computed name. False when the token at hand is none of them.
    private mutating func namedMember() -> Bool {
        let token = peek()
        switch token.kind {
        case .word:
            let modifier = Self.modifiers.contains(token.text) || (typed && Self.typedModifiers.contains(token.text))
            take(modifier && modifiesMember ? .keyword : .property)
        case .privateName: take(.property)
        case .string, .number: take()
        case .sign:
            if isNext("[") {
                enclosed { $0.expression(commas: true) }
            } else if isNext("*") {
                take(.keyword)
            } else {
                return false
            }
        case .template, .regexp, .variable, .end: return false
        }
        return true
    }

    /// The next piece of a class's body.
    private mutating func classMember() {
        if isNext("static"), isNext("{", 1) {
            take(.keyword)
            block()
        } else if isNext("(") || isNext("<") || isNext(":") {
            signature()
        } else if isNext("@") {
            decorator()
        } else if take(if: "=", .symbol) {
            expression()
        } else if !namedMember() {
            take(isNext("!") ? .symbol : .plain)
        }
    }

    /// The next piece of an object literal.
    mutating func member() {
        if isNext("(") || isNext("<") {
            signature()
        } else if take(if: ":") || take(if: "...") {
            expression()
        } else if take(if: "=", .symbol) {
            expression()
        } else if !namedMember() {
            take()
        }
    }

    mutating func decorator() {
        take(.meta)
        if peek().kind == .word {
            take()
        }
        while isNext(".") {
            memberName()
        }
        if isNext("(") {
            enclosed { $0.element() }
        }
    }

    // MARK: Patterns

    /// A declared name, or the names inside `{}` or `[]`.
    mutating func pattern() {
        take(if: "...")
        if isNext("{") {
            enclosed { $0.patternProperty() }
        } else if isNext("[") {
            enclosed { script in
                if script.take(if: "=", .symbol) {
                    script.expression()
                } else if !script.take(if: ",") {
                    script.pattern()
                }
            }
        } else if peek().kind == .word {
            take(isNext("this") ? .keyword : .function)
        }
    }

    private mutating func patternProperty() {
        if take(if: "=", .symbol) {
            expression()
        } else if take(if: ":") || take(if: "...") {
            pattern()
        } else if isNext("[") {
            enclosed { $0.expression(commas: true) }
        } else if peek().kind == .word {
            take(isNext(":", 1) || isNext("=", 1) ? .property : .function)
        } else {
            take()
        }
    }

    /// A function's parameters in their parentheses.
    mutating func parameters() {
        enclosed { $0.parameter() }
    }

    private static let access: Set<String> = ["public", "private", "protected", "readonly", "override"]

    private mutating func parameter() {
        if isNext(":") {
            returnType()
        } else if take(if: "=", .symbol) {
            expression()
        } else if isNext("@") {
            decorator()
        } else if typed, Self.access.contains(peek().text), peek(1).kind == .word {
            take(.keyword)
        } else if isNext("{") || isNext("[") || peek().kind == .word {
            pattern()
        } else {
            take()
        }
    }

    /// Whether the braces at hand give a name without a colon a default.
    var hasShortDefault: Bool {
        guard isNext("{") else {
            return false
        }
        var index = at + 1
        while index < closers[at] {
            let isName = tokens[index].kind == .word && (isToken(index - 1, "{") || isToken(index - 1, ","))
            if isName, isToken(index + 1, "=") {
                return true
            }
            let isOpen = tokens[index].kind == .sign && ["(", "[", "{"].contains(tokens[index].text)
            index = isOpen ? max(index, closers[index]) + 1 : index + 1
        }
        return false
    }

    mutating func skipType() {
        while !done, !isNext("="), !isNext(","), !isNext(";") {
            at = ["(", "[", "{"].contains(peek().text) ? closers[at] : at
            take()
        }
    }
}
