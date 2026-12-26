/// Rust's expressions.
extension NCodeRust {
    /// One expression, up to what ends it: a comma, a semicolon, a closing bracket or `=>`. `isHead`: a `{` ends it
    /// too, since it starts the block of an `if` or a `match`.
    mutating func expression(isHead: Bool = false) {
        deeper { $0.readExpression(isHead: isHead) }
    }

    private mutating func readExpression(isHead: Bool) {
        var afterValue = false
        while !isDone {
            let unit = sheet.unit(spot)
            if ")]},;".utf16.contains(unit) || at("=>") || (isHead && unit == UInt16(ascii: "{")) {
                return
            }
            if literal() {
                afterValue = true
            } else if let name = peek() {
                afterValue = operand(name, isHead: isHead)
                if Self.blocks.contains(name), afterValue, isOver() {
                    return
                }
            } else if unit == UInt16(ascii: "{") {
                block()
                if isOver() {
                    return
                }
                afterValue = true
            } else if unit == UInt16(ascii: "(") || unit == UInt16(ascii: "[") {
                list()
                afterValue = true
            } else if unit == UInt16(ascii: "|"), !afterValue {
                closure()
            } else if unit == UInt16(ascii: "<"), !afterValue {
                generics()
            } else if at("::<") {
                sign()
                generics()
                afterValue = true
            } else if isChain, at("&&") {
                // The web does not know `if let a = b && c`.
                mark(to: spot + 2, .plain)
                afterValue = false
            } else {
                afterValue = sign() == "?"
            }
        }
    }

    private static let blocks: Set<String> = ["if", "while", "match", "for"]

    /// After a block: whether its expression ends there.
    private mutating func isOver() -> Bool {
        peek() != "else" && !at(".") && !at("?")
    }

    /// `(a, b)`, `[0; 4]`.
    private mutating func list() {
        sign()
        while !isDone, !")]}".utf16.contains(sheet.unit(spot)) {
            let start = spot
            if at("#[") {
                attribute()
            }
            expression()
            if at(",") || at(";") || spot == start {
                sign()
            }
        }
        sign()
    }

    private mutating func closure() {
        if at("||") {
            mark(to: spot + 2, .plain)
        } else {
            sign(isPlain: true)
            while !isDone, !at("|") {
                let start = spot
                pattern(isClosure: true)
                annotation()
                if at(",") || spot == start {
                    sign()
                }
            }
            sign(isPlain: true)
        }
        if at("->") {
            sign()
            typed()
        }
    }

    /// A word of an expression and what belongs to it. Whether it is a value.
    private mutating func operand(_ name: String, isHead: Bool) -> Bool {
        let isField = sheet.unit(spot - 1) == UInt16(ascii: ".") && !sheet.has("..", at: spot - 2, before: end)
        if isField, name != "await" {
            word(.property)
            return true
        }
        switch name {
        case "if", "while":
            word(.keyword)
            let last = isChain
            isChain = peek() == "let"
            expression(isHead: true)
            isChain = last
            block()
            return true
        case "match":
            word(.keyword)
            expression(isHead: true)
            arms()
            return true
        case "for":
            word(.keyword)
            pattern()
            if keyword("in") {
                expression(isHead: true)
            }
            block()
            return true
        case "let":
            word(.keyword)
            pattern()
            return false
        case "as":
            word(.keyword)
            typed(isCast: true)
            return true
        case "break", "continue":
            word(.keyword)
            if at("'") {
                _ = literal(isLabel: true)
            }
            return false
        case "true", "false":
            word(.constant)
            return true
        default: break
        }
        if Self.keywords.contains(name) {
            word(.keyword)
            return name == "self" || name == "await" || name == "crate" || name == "super"
        }
        if isMacro() {
            macro(.function)
            return true
        }
        let isStruct = !isHead && hasAfterWord("{")
        if isStruct {
            word(.type)
            literalFields()
        } else {
            word(hasAfterWord("::") && !hasAfterWord("::<") ? .type : .plain)
        }
        return true
    }

    /// `{ name: value, short, ..rest }`.
    private mutating func literalFields() {
        settle()
        sign()
        while !isDone, !at("}") {
            let start = spot
            if peek() != nil, hasAfterWord(":"), !hasAfterWord("::") {
                word(.property)
                sign()
            }
            expression()
            if at(",") || spot == start {
                sign()
            }
        }
        sign()
    }

    /// A `match`'s arms.
    private mutating func arms() {
        guard at("{") else {
            return
        }
        sign()
        while !isDone, !at("}") {
            let start = spot
            if at("#[") {
                attribute()
            }
            pattern()
            if keyword("if") {
                expression()
            }
            if at("=>") {
                sign()
                expression()
            }
            if at(",") || spot == start {
                sign()
            }
        }
        sign()
    }
}
