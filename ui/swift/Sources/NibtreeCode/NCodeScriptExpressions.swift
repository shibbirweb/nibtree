/// A script's expressions.
extension NCodeScript {
    /// What comes after a piece of an expression.
    private enum Step {
        case operand, sign, stop
    }

    /// One expression, up to the token that cannot be part of it.
    mutating func expression(commas: Bool = false) {
        var conditions = 0
        var step = Step.operand
        while !done, step != .stop {
            step = step == .operand ? operand(inCondition: conditions > 0) : after(commas: commas, &conditions)
        }
    }

    private mutating func operand(inCondition: Bool) -> Step {
        let token = peek()
        switch token.kind {
        case .number, .string, .regexp: take()
        case .template: template()
        case .privateName, .variable: take(.property)
        case .word: return word(token.text)
        case .end: return .stop
        case .sign: return sign(token.text, inCondition: inCondition)
        }
        return .sign
    }

    private mutating func sign(_ text: String, inCondition: Bool) -> Step {
        switch text {
        case "(":
            if opensArrow(at, inCondition: inCondition) {
                parameters()
                if isNext(":") {
                    returnType()
                }
                return arrowBody()
            }
            enclosed { $0.expression(commas: true) }
        case "[", "{":
            let close = closers[at]
            if tokens.indices.contains(close + 1), tokens[close + 1].kind == .sign, tokens[close + 1].text == "=" {
                pattern()
            } else if text == "[" {
                enclosed { $0.element() }
            } else {
                enclosed { $0.member() }
            }
        case "<" where typed && closeAngle(at) != nil:
            // A generic arrow function, or a cast.
            typeParameters()
            return .operand
        case ")", "]", "}", ";", ",", ":":
            return .stop
        case ".", "?.":
            memberName()
        case "=>", "...", "${":
            take()
            return .operand
        case "@":
            decorator()
            return .operand
        default:
            take(.symbol)
            return .operand
        }
        return .sign
    }

    private mutating func word(_ text: String) -> Step {
        switch text {
        case "this", "null", "import":
            take(.keyword)
        case "true", "false", "super":
            take(.constant)
        case "function":
            function()
        case "class":
            classLike(declared: false)
        case "typeof", "void", "delete", "await", "yield":
            take(.keyword)
            take(if: "*", .keyword)
            return .operand
        case "async" where startsAsync:
            take(.keyword)
            return .operand
        case "new":
            take(.keyword)
            if isNext(".") {
                memberName()
            } else if peek().kind == .word, !isNext(".", 1),
                !["this", "class", "function", "new"].contains(peek().text)
            {
                take(.type)
            } else {
                return .operand
            }
        case "return", "if", "else", "for", "while", "const", "var", "case", "switch", "break", "continue", "throw",
            "try":
            return .stop
        default:
            if isNext("=>", 1) {
                take(.function)
                return arrowBody()
            }
            take()
        }
        return .sign
    }

    /// Whether `async` starts a function here, rather than being a name.
    private var startsAsync: Bool {
        if peek(1).afterNewline {
            return false
        }
        return isNext("function", 1) || (peek(1).kind == .word && isNext("=>", 2))
            || (isNext("(", 1) && opensArrow(at + 1, inCondition: false)) || (typed && isNext("<", 1))
    }

    /// What follows a whole operand: a member, a call, an operator or the expression's end.
    private mutating func after(commas: Bool, _ conditions: inout Int) -> Step {
        let token = peek()
        if token.kind == .template {
            template()
            return .sign
        }
        if token.kind == .word {
            return wordAfter(token)
        }
        guard token.kind == .sign else {
            return .stop
        }
        switch token.text {
        case ".", "?.":
            memberName()
            return .sign
        case "(":
            enclosed { $0.element() }
            return .sign
        case "[":
            enclosed { $0.expression(commas: true) }
            return .sign
        case "!", "++", "--":
            if token.afterNewline {
                return .stop
            }
            take(.symbol)
            return .sign
        case "=>":
            return arrowBody()
        case "<" where typed && startsTypeArguments:
            typeArguments()
            return .sign
        case ")", "]", "{", "}", "${", ";", "@", "...":
            return .stop
        case ",":
            if !commas {
                return .stop
            }
            take()
        case ":":
            if conditions == 0 {
                return .stop
            }
            conditions -= 1
            take(.symbol)
        case "?":
            conditions += 1
            take(.symbol)
        default:
            take(.symbol)
        }
        return .operand
    }

    private mutating func wordAfter(_ token: NCodeToken) -> Step {
        switch token.text {
        case "in", "instanceof":
            take(.keyword)
            return .operand
        case "as" where !token.afterNewline, "satisfies" where typed && !token.afterNewline:
            take(.keyword)
            if !take(if: "const", .keyword) {
                type()
            }
            return .sign
        default:
            return .stop
        }
    }

    /// A dot and the name after it.
    mutating func memberName() {
        take(isNext(".") ? .symbol : .plain)
        if peek().kind == .word || peek().kind == .privateName {
            take(.property)
        }
    }

    private mutating func arrowBody() -> Step {
        take(if: "=>")
        if isNext("{") {
            block()
            return .sign
        }
        return .operand
    }

    /// One item of a list or of a call's arguments.
    mutating func element() {
        if !take(if: ",") {
            expression()
        }
    }

    /// Whether the parenthesis at `index` holds an arrow function's parameters. Inside a condition a colon after it is
    /// the condition's own, not a return type.
    private func opensArrow(_ index: Int, inCondition: Bool) -> Bool {
        var next = closers[index] + 1
        guard next < tokens.count, tokens[next].kind == .sign else {
            return false
        }
        if tokens[next].text == "=>" {
            return true
        }
        guard typed, !inCondition, tokens[next].text == ":" else {
            return false
        }
        next += 1
        var angles = 0
        while next < tokens.count {
            let token = tokens[next]
            if token.kind == .sign {
                switch token.text {
                case "=>": return true
                case "(", "[", "{": next = closers[next]
                case "<": angles += 1
                case ">": angles -= 1
                case "," where angles > 0: break
                case ".", "|", "&": break
                default: return false
                }
            }
            next += 1
        }
        return false
    }
}
