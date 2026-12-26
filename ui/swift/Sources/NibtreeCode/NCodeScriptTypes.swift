/// A script's types.
extension NCodeScript {
    /// A colon and the type after it, which may be a test such as `value is string`.
    mutating func returnType() {
        take()
        if isNext("asserts"), isWord(1) {
            take(.keyword)
            if !isNext("is", 1) {
                take(isNext("this") ? .keyword : .plain)
                return
            }
        }
        if peek().kind == .word, isNext("is", 1), !peek(1).afterNewline {
            take(isNext("this") ? .keyword : .plain)
            take(.keyword)
        }
        type()
    }

    mutating func typeList() {
        repeat {
            type()
        } while take(if: ",")
    }

    /// A conditional type's marks: `A extends B ? C : D`.
    private struct Conditions {
        /// An `extends` came, so a question mark asks; `x as A ? b : c` is not a type.
        var asks = false
        var open = 0
    }

    /// One type, up to the token that cannot be part of it.
    mutating func type() {
        var conditions = Conditions()
        var needsName = true
        while !done {
            let before = at
            if needsName {
                needsName = typeStart()
            } else {
                needsName = typeAfter(&conditions)
            }
            if at == before {
                return
            }
        }
    }

    /// The start of a type. True when a type must still follow, as after `keyof`.
    private mutating func typeStart() -> Bool {
        let token = peek()
        switch token.kind {
        case .number, .string: take()
        case .template: template(types: true)
        case .word: return typeWord(token.text)
        case .regexp, .privateName, .variable, .end: break
        case .sign:
            switch token.text {
            case "(":
                let next = closers[at] + 1
                if tokens.indices.contains(next), tokens[next].kind == .sign, tokens[next].text == "=>" {
                    parameters()
                    take()
                    return true
                }
                enclosed { $0.type() }
            case "<":
                typeParameters()
                return true
            case "[": enclosed { $0.tupleItem() }
            case "{": enclosed { $0.typeMember() }
            case "|", "&", "-", "+":
                take(.symbol)
                return true
            case "=>", "...":
                take()
                return true
            default: break
            }
        }
        return false
    }

    private mutating func typeWord(_ text: String) -> Bool {
        switch text {
        case "void", "null", "this": take(.keyword)
        case "true", "false": take(.constant)
        case "import":
            take(.keyword)
            if isNext("(") {
                enclosed { $0.take() }
            }
        case "typeof":
            take(.keyword)
            if peek().kind == .word {
                take(isNext("this") || isNext("import") ? .keyword : .plain)
            }
            while isNext(".") {
                memberName()
            }
        case "keyof", "unique", "infer", "readonly", "abstract", "new":
            let next = peek(1)
            let opens = next.kind == .sign && ["(", "[", "{", "<"].contains(next.text)
            if next.kind == .word || (opens && text != "infer" && !(text != "new" && next.text == "<")) {
                take(.keyword)
                return true
            }
            take(.type)
        default: take(.type)
        }
        return false
    }

    /// What follows a whole type. True when another type must follow it, as after `|`.
    private mutating func typeAfter(_ conditions: inout Conditions) -> Bool {
        let token = peek()
        if token.kind == .word, token.text == "extends" {
            conditions.asks = true
            take(.keyword)
            return true
        }
        guard token.kind == .sign else {
            return false
        }
        switch token.text {
        case "|", "&":
            take(.symbol)
            return true
        case "?" where conditions.asks:
            conditions.open += 1
            take(.symbol)
            return true
        case ":" where conditions.open > 0:
            conditions.open -= 1
            take(.symbol)
            return true
        case "<": typeArguments()
        case "[" where !token.afterNewline: enclosed { $0.type() }
        case ".":
            take(.symbol)
            if peek().kind == .word {
                take(.type)
            }
        default: break
        }
        return false
    }

    private mutating func tupleItem() {
        let named = isNext(":", 1) || (isNext("?", 1) && isNext(":", 2))
        if peek().kind == .word, named {
            take(.property)
        } else if isNext(",") || isNext("?") || isNext(":") || isNext("...") {
            take()
        } else {
            type()
        }
    }

    /// The next piece of an object type's or an interface's body.
    mutating func typeMember() {
        let token = peek()
        if token.kind == .word {
            let names = peek(1).kind != .sign && peek(1).kind != .end
            let modifier = ["readonly", "get", "set", "async"].contains(token.text) && (names || isNext("[", 1))
            let makes = token.text == "new" && isNext("(", 1)
            take(modifier || makes ? .keyword : .property)
        } else if isNext("(") || isNext("<") || isNext(":") {
            signature()
        } else if isNext("[") {
            if peek(1).kind == .word, isNext(":", 2) || isNext("in", 2) {
                enclosed { $0.indexPart() }
            } else {
                enclosed { $0.expression(commas: true) }
            }
        } else {
            take(isNext("+") || isNext("-") ? .symbol : .plain)
        }
    }

    /// A piece of `[key: string]` or `[Key in Keys as Name]`.
    private mutating func indexPart() {
        if isNext(":") {
            returnType()
        } else if isNext("in") || isNext("as") {
            take(.keyword)
            // The web has no color for a lone name here.
            if peek().kind == .word, isNext("]", 1) {
                take()
            } else {
                type()
            }
        } else {
            // `[Key in Keys]` has a color only after `readonly`.
            let isMapped = isNext("in", 1) && !isToken(at - 2, "readonly")
            take(peek().kind == .word && !isMapped ? .property : .plain)
        }
    }

    // MARK: Angle brackets

    /// The `>` that closes the `<` at `index`, or nil when it is a comparison.
    func closeAngle(_ index: Int) -> Int? {
        var spot = index
        var angles = 0
        let limit = min(tokens.count, index + 400)
        while spot < limit {
            let token = tokens[spot]
            if token.kind == .sign {
                switch token.text {
                case "<": angles += 1
                case ">":
                    angles -= 1
                    if angles == 0 {
                        return spot
                    }
                case "(", "[", "{": spot = closers[spot]
                case ",", ".", "|", "&", "?", ":", "=", "=>", "-", "...": break
                default: return nil
                }
            }
            spot += 1
        }
        return nil
    }

    /// Whether the `<` at hand opens type arguments: it closes, and what follows cannot be an operand.
    var startsTypeArguments: Bool {
        guard let close = closeAngle(at) else {
            return false
        }
        guard close + 1 < tokens.count else {
            return true
        }
        let next = tokens[close + 1]
        switch next.kind {
        case .template: return true
        case .sign: return !["[", "-", "+", "!", "~", "<", ">", "++", "--", "=>"].contains(next.text)
        case .word: return next.afterNewline || next.text == "implements"
        case .number, .string, .regexp, .privateName, .variable, .end: return false
        }
    }

    mutating func typeArguments() {
        guard let close = closeAngle(at) else {
            take(.symbol)
            return
        }
        within(close) { script in
            if !script.take(if: ",") {
                script.type()
            }
        }
    }

    mutating func typeParameters() {
        guard let close = closeAngle(at) else {
            take(.symbol)
            return
        }
        within(close) { $0.typeParameter() }
    }

    private mutating func typeParameter() {
        if isNext("extends") || ((isNext("in") || isNext("out") || isNext("const")) && peek(1).kind == .word) {
            let bound = isNext("extends")
            take(.keyword)
            if bound {
                type()
            }
        } else if take(if: "=", .symbol) {
            type()
        } else if peek().kind == .word {
            take(.type)
        } else {
            // A cast to a type that is more than a name.
            let before = at
            type()
            if at == before {
                take()
            }
        }
    }
}
