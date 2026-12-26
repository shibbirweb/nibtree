/// Go's types and expressions.
extension NCodeGo {
    /// One type, when one is here.
    mutating func type() {
        guard !done, depth < 100 else {
            return
        }
        depth += 1
        defer { depth -= 1 }
        if peek().kind == .sign {
            switch peek().text {
            case "*":
                take(.keyword)
                type()
            case "(": enclosed { $0.type() }
            case "[":
                enclosed { go in
                    if !go.take(if: "...") {
                        go.expression()
                    }
                }
                type()
            case "<-":
                take()
                type()
            default: break
            }
            return
        }
        switch peek().text {
        case "func":
            take()
            signature()
        case "interface":
            take()
            if isNext("{") {
                enclosed { $0.interfaceMember() }
            }
        case "struct":
            take()
            if isNext("{") {
                enclosed { $0.field() }
            }
        case "map":
            take()
            if isNext("[") {
                enclosed { $0.type() }
            }
            type()
        case "chan":
            take()
            take(if: "<-")
            type()
        default: typeName()
        }
    }

    /// `Name`, `package.Name` or `Name[int]`.
    private mutating func typeName() {
        guard isName(at) else {
            return
        }
        while isNext(".", 1), isName(at + 2) {
            take()
            take()
        }
        take(.type)
        if isNext("["), !isLineOver {
            typeList()
        }
    }

    private mutating func typeList() {
        enclosed { go in
            go.type()
            go.take(if: ",")
        }
    }

    /// `~int | string`.
    mutating func constraint() {
        repeat {
            if isNext("~") {
                take(.keyword)
            }
            type()
        } while take(if: "|")
    }

    private mutating func interfaceMember() {
        if isName(at), isNext("(", 1) {
            take(.property)
            signature()
        } else {
            constraint()
        }
        take(if: ";")
    }

    private mutating func field() {
        if isName(at), isFieldName {
            names(.property)
        }
        type()
        if peek().kind == .string {
            take()
        }
        take(if: ";")
    }

    /// The name at hand has a type after it, so it is no type itself.
    private var isFieldName: Bool {
        let next = token(at + 1)
        if isAfterLine(at + 1) || next.kind == .string || isNext(".", 1) || isNext("}", 1) || isNext(";", 1) {
            return false
        }
        if isNext("[", 1) {
            let after = closers[at + 1] + 1
            return !isAfterLine(after) && token(after).kind != .string && !isToken(after, "}")
        }
        return true
    }

    // MARK: Expressions

    private static let typeWords: Set<String> = ["struct", "interface", "map", "chan"]

    /// One expression, up to a comma, an assignment, a closing bracket or the end of the line. `isHead`: a `{` starts
    /// the block of a statement.
    mutating func expression(isHead: Bool = false) {
        let start = at
        var afterValue = false
        while !done {
            if at > start, isLineOver {
                return
            }
            let next = peek()
            if next.kind == .word {
                afterValue = operand(next.text, isHead: isHead)
            } else if next.kind != .sign {
                take()
                afterValue = true
            } else if next.text == "(" {
                enclosed { go in
                    go.expression()
                    _ = go.take(if: ",") || go.take(if: "...")
                }
                afterValue = true
            } else if next.text == "[" {
                bracket(afterValue: afterValue)
                literal(isHead: isHead && afterValue)
                afterValue = true
            } else if next.text == "." {
                member()
                afterValue = true
            } else if [")", "]", "}", "{", ",", ";", ":", ":=", "="].contains(next.text) || isAssignment(next.text) {
                return
            } else {
                afterValue = false
                take()
            }
        }
    }

    private func isAssignment(_ sign: String) -> Bool {
        sign.hasSuffix("=") && !["==", "!=", "<=", ">="].contains(sign)
    }

    /// A word of an expression and what belongs to it. Whether it is a value.
    private mutating func operand(_ word: String, isHead: Bool) -> Bool {
        if word == "func" {
            take()
            signature()
            block()
            return true
        }
        if Self.typeWords.contains(word) {
            type()
            literal(isHead: false)
            return true
        }
        guard isName(at) else {
            if word == "nil", isAfterLine(at + 1), !isNext("}", 1), at + 1 < tokens.count {
                // At the end of a line before another statement the web's parser takes it for a name.
                takeBare()
            } else {
                take()
            }
            return word == "nil"
        }
        if word == "make" || word == "new", isNext("(", 1) {
            take()
            allocation()
            return true
        }
        if !isHead, isTypedLiteral {
            typeName()
            literal(isHead: false)
            return true
        }
        take()
        if isNext("["), closers[at] + 1 < tokens.count, isToken(closers[at] + 1, "("), isTypeList {
            typeList()
        }
        return true
    }

    /// `Point{`, `geo.Point{` or `Pair[int]{`.
    private var isTypedLiteral: Bool {
        var index = at + 1
        if isToken(index, "."), isName(index + 1) {
            index += 2
        }
        if isToken(index, "["), isToken(closers[index] + 1, "{") {
            index = closers[index] + 1
        }
        return isToken(index, "{") && !token(index).afterNewline
    }

    /// Whether what is in the brackets at hand could be types: `f[int](x)`.
    private var isTypeList: Bool {
        let close = closers[at]
        return at + 1 < close && (at + 1..<close).allSatisfy { index in
            let token = token(index)
            return token.kind == .word || (token.kind == .sign && [",", ".", "*", "[", "]"].contains(token.text))
        }
    }

    /// `make([]int, 4)`: its first part is a type.
    private mutating func allocation() {
        enclosed { go in
            let isPlainName = go.isName(go.at) && (go.isNext(")", 1) || go.isNext(",", 1))
            if isPlainName {
                go.take()
            } else {
                go.type()
            }
            while go.take(if: ",") {
                go.expression()
            }
        }
    }

    /// An index or a slice after a value; else the start of an array's type.
    private mutating func bracket(afterValue: Bool) {
        guard afterValue else {
            type()
            return
        }
        enclosed { go in
            go.expression()
            _ = go.take(if: ":") || go.take(if: ",")
        }
    }

    /// `.name` or `.(Type)`.
    private mutating func member() {
        take()
        if isNext("(") {
            enclosed { go in
                if go.isNext("type") {
                    go.switchesTypes = true
                    go.take()
                } else {
                    go.type()
                }
            }
        } else if peek().kind == .word {
            take(isName(at) ? .property : .plain)
        }
    }

    /// `{a, key: b}` after a type.
    private mutating func literal(isHead: Bool) {
        guard isNext("{"), !isHead else {
            return
        }
        enclosed { go in
            if go.isNext("{") {
                go.literal(isHead: false)
            } else {
                go.expression()
            }
            _ = go.take(if: ":") || go.take(if: ",")
        }
    }
}
