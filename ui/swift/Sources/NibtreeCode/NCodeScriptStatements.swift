/// The statements and declarations of a script.
extension NCodeScript {
    mutating func block() {
        enclosed { $0.statement() }
    }

    /// One statement, or a piece of one: the caller goes on with whatever is left.
    mutating func statement() {
        let token = peek()
        if token.kind == .sign {
            switch token.text {
            case "{": block()
            case ";": take()
            case "@": decorator()
            default: expression(commas: true)
            }
            return
        }
        guard token.kind == .word else {
            expression(commas: true)
            return
        }
        if typed, typeStatement(token.text) {
            return
        }
        switch token.text {
        case "if", "while", "switch", "with":
            take(.keyword)
            if isNext("(") {
                enclosed { $0.expression(commas: true) }
            }
        case "catch":
            take(.keyword)
            if isNext("(") {
                parameters()
            }
        case "for":
            take(.keyword)
            take(if: "await", .keyword)
            if isNext("(") {
                enclosed { $0.loopPart() }
            }
        case "else", "do", "try", "finally", "debugger":
            take(.keyword)
        case "return", "throw", "case":
            take(.keyword)
            if !peek().afterNewline {
                expression(commas: true)
            }
            if token.text == "case" {
                take(if: ":")
            }
        case "default":
            take(.keyword)
            take(if: ":")
        case "break", "continue":
            take(.keyword)
            if isWord(0) {
                take(.property)
            }
        case "async" where isNext("function", 1) && !peek(1).afterNewline:
            take(.keyword)
            function()
        case "function":
            function()
        case "class":
            classLike(declared: true)
        case "const", "let", "var":
            declaration()
        case "import" where !isNext("(", 1) && !isNext(".", 1):
            importing()
        case "export":
            exporting()
        default:
            if isNext(":", 1) {
                take(.property)
                take()
            } else {
                expression(commas: true)
            }
        }
    }

    /// TypeScript's own declarations. False when `text` is an ordinary word here.
    private mutating func typeStatement(_ text: String) -> Bool {
        switch text {
        case "const" where isNext("enum", 1):
            take(.keyword)
        case "abstract" where isNext("class", 1):
            take(.keyword)
        case "global" where isNext("{", 1):
            take(.keyword)
        case "declare" where isWord(1) && !["in", "as", "instanceof", "satisfies"].contains(peek(1).text):
            take(.keyword)
        case "interface" where isWord(1):
            take(.keyword)
            take(.type)
            if isNext("<") {
                typeParameters()
            }
            if take(if: "extends", .keyword) {
                typeList()
            }
            if isNext("{") {
                enclosed { $0.typeMember() }
            }
        case "type" where isWord(1) && (isNext("=", 2) || isNext("<", 2)):
            take(.keyword)
            take(.type)
            if isNext("<") {
                typeParameters()
            }
            if take(if: "=", .symbol) {
                type()
            }
        case "enum" where isWord(1):
            take(.keyword)
            take(.type)
            if isNext("{") {
                enclosed { $0.enumMember() }
            }
        case "namespace" where isWord(1), "module" where isWord(1):
            take(.keyword)
            take(.function)
            while isNext(".") {
                memberName()
            }
        default:
            return false
        }
        return true
    }

    private mutating func enumMember() {
        if peek().kind == .word {
            take(.property)
        } else if take(if: "=", .symbol) {
            expression()
        }
    }

    private mutating func loopPart() {
        if isNext("const") || isNext("let") || isNext("var") {
            declaration()
        } else if isNext("of") || isNext("in") {
            take(.keyword)
            expression(commas: true)
        } else {
            expression(commas: true)
        }
    }

    /// `const a = 1, { b } = c`.
    private mutating func declaration() {
        take(.keyword)
        // The web's parser loses its way after `{ name = "you" }`: a type or another name after it has no color.
        let isLost = hasShortDefault
        var isFirst = true
        repeat {
            if isLost, !isFirst {
                take()
            } else {
                pattern()
            }
            isFirst = false
            take(if: "!", .symbol)
            if isNext(":") {
                if isLost {
                    skipType()
                } else {
                    returnType()
                }
            }
            if take(if: "=", .symbol) {
                expression()
            }
        } while take(if: ",")
    }

    /// Whether the braces at hand give a name without a colon a default.
    private var hasShortDefault: Bool {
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

    private mutating func skipType() {
        while !done, !isNext("="), !isNext(","), !isNext(";") {
            at = ["(", "[", "{"].contains(peek().text) ? closers[at] : at
            take()
        }
    }

    /// A function from its keyword to its body.
    mutating func function() {
        take(.keyword)
        take(if: "*", .keyword)
        if peek().kind == .word {
            take(.function)
        }
        signature()
    }

    /// Type parameters, parameters, return type and body, each when there is one.
    mutating func signature() {
        if isNext("<") {
            typeParameters()
        }
        if isNext("(") {
            parameters()
        }
        if isNext(":") {
            returnType()
        }
        if isNext("{") {
            block()
        }
    }

    // MARK: Modules

    private mutating func importing() {
        take(.keyword)
        if isNext("type") || isNext("defer"), isNext("{", 1) || isNext("*", 1) || (isWord(1) && !isNext("from", 1)) {
            take(.keyword)
        }
        while !done {
            if isNext("{") {
                enclosed { $0.importName() }
            } else if isNext("*") || isNext("as") || (isNext("from") && peek(1).kind == .string) {
                take(.keyword)
            } else if peek().kind == .word {
                take(.function)
            } else if !take(if: ",") {
                break
            }
        }
        if peek().kind == .string {
            take()
        }
    }

    private mutating func importName() {
        if isNext("type"), peek(1).kind == .word, !isNext("as", 1) {
            take(.keyword)
        } else if take(if: "as", .keyword) {
            if peek().kind == .word {
                take(.function)
            }
        } else if isNext("default") {
            take(.keyword)
        } else if peek().kind == .word {
            // `a as b` declares b only.
            take(isNext("as", 1) ? .plain : .function)
        } else {
            take()
        }
    }

    private mutating func exporting() {
        take(.keyword)
        if take(if: "default", .keyword) {
            if !["function", "class", "async", "abstract", "interface"].contains(peek().text) {
                expression()
            }
            return
        }
        if take(if: "=", .symbol) {
            expression()
            return
        }
        if isNext("type"), isNext("{", 1) || isNext("*", 1) {
            take(.keyword)
        }
        guard isNext("{") || isNext("*") else {
            return
        }
        if isNext("{") {
            enclosed { $0.exportName() }
        } else {
            take(.keyword)
            if take(if: "as", .keyword), peek().kind == .word {
                take()
            }
        }
        if isNext("from"), peek(1).kind == .string {
            take(.keyword)
            take()
        }
    }

    private mutating func exportName() {
        let word = isNext("as") || isNext("default") || (isNext("type") && peek(1).kind == .word && !isNext("as", 1))
        take(word ? .keyword : .plain)
    }
}
