/// Go's statements and declarations.
extension NCodeGo {
    mutating func block() {
        if isNext("{") {
            enclosed { $0.statement() }
        }
    }

    mutating func statement() {
        let next = peek()
        guard next.kind == .word else {
            if isNext("{") {
                block()
            } else if isNext(";") {
                take()
            } else {
                simple()
            }
            return
        }
        switch next.text {
        case "package":
            take()
            names(.function)
        case "import":
            take()
            list { go in
                go.names(.function)
                go.take(if: ".")
                if go.peek().kind == .string {
                    go.take()
                }
            }
        case "func" where isName(at + 1) || isMethod: function()
        case "type":
            take()
            list { $0.typeDeclaration() }
        case "const", "var":
            take()
            list { $0.variables() }
        case "if", "for", "switch", "select": header(next.text)
        case "else": take()
        case "case", "default": label(isType: false)
        case "break", "continue", "goto":
            take()
            if isName(at), !isLineOver {
                take(.property)
            }
        case "return", "go", "defer", "fallthrough":
            take()
            if !isLineOver {
                simple()
            }
        default:
            if isName(at), isNext(":", 1) {
                take(.property)
                take()
            } else {
                simple()
            }
        }
    }

    /// `func (receiver) name(`.
    private var isMethod: Bool {
        guard isNext("(", 1) else {
            return false
        }
        let close = closers[at + 1]
        return isName(close + 1) && isToken(close + 2, "(") && !token(close + 1).afterNewline
    }

    private mutating func function() {
        take()
        if isNext("(") {
            parameters()
            take(.property)
        } else {
            take(.function)
            if isNext("[") {
                typeParameters()
            }
        }
        signature()
        if !isLineOver {
            block()
        }
    }

    /// One declaration, or several in parentheses.
    private mutating func list(_ item: (inout NCodeGo) -> Void) {
        if isNext("(") {
            enclosed(item)
        } else {
            item(&self)
        }
    }

    private mutating func typeDeclaration() {
        guard isName(at) else {
            return
        }
        take(.type)
        // `[T any]`, not the length of an array.
        if isNext("["), isName(at + 1), !isNext("]", 2) {
            typeParameters()
        }
        take(if: "=")
        type()
    }

    private mutating func variables() {
        names(.function)
        if !isLineOver, !isNext("=") {
            type()
        }
        if !isLineOver, take(if: "=") {
            simple(isAssigned: true)
        }
    }

    /// Declarations, assignments and expressions, up to the end of the statement. `isHead`: a `{` ends it too.
    mutating func simple(isHead: Bool = false, isAssigned: Bool = false) {
        // Where in its list a value is. The web's parser takes a `nil` in the second place for a name, and the first
        // one after an assignment too: `return 1, nil`, `x = nil`.
        var place = isAssigned ? 1 : 0
        if hasNames(before: ":=") {
            names(.function)
        }
        while !done {
            let before = at
            if place == 1, isNext("nil"), isAfterLine(at + 1) || isNext(",", 1) || isNext("}", 1) {
                takeBare()
            } else {
                expression(isHead: isHead)
            }
            if at > before, isLineOver {
                return
            }
            let next = peek()
            let goesOn = next.kind == .sign && (next.text == "," || next.text == ":=" || next.text.hasSuffix("="))
            guard goesOn else {
                return
            }
            place = isNext(",") ? place + 1 : 1
            take()
        }
    }

    /// `if x := f(); x > 0 {`, with the block after it.
    private mutating func header(_ kind: String) {
        take()
        switchesTypes = false
        while !done, !isNext("{") {
            let before = at
            simple(isHead: true)
            take(if: ";")
            if at == before {
                return
            }
        }
        let isType = kind == "switch" && switchesTypes
        switchesTypes = false
        guard kind == "switch" || kind == "select", isNext("{") else {
            block()
            return
        }
        enclosed { go in
            if go.isNext("case") || go.isNext("default") {
                go.label(isType: isType)
            } else {
                go.statement()
            }
        }
    }

    /// `case a, b:` or `default:`.
    private mutating func label(isType: Bool) {
        let isCase = isNext("case")
        take()
        if isCase, isType {
            repeat {
                type()
            } while take(if: ",")
        } else if isCase {
            simple()
        }
        take(if: ":")
    }

    // MARK: Functions

    /// `(a int, b string)` and what comes back.
    mutating func signature() {
        guard isNext("(") else {
            return
        }
        parameters()
        if isLineOver {
            return
        }
        if isNext("(") {
            parameters()
        } else {
            type()
        }
    }

    mutating func parameters() {
        let close = closers[at]
        if close == tokens.count {
            // Never closed: the body comes next all the same.
            take()
            return
        }
        let isNamed = hasNamedPart(before: close)
        enclosed { go in
            if isNamed {
                go.names(.function)
            }
            go.take(if: "...")
            go.type()
            go.take(if: ",")
        }
    }

    /// Whether one of the parts between commas is a name with its type. Then all of them have names.
    private func hasNamedPart(before close: Int) -> Bool {
        var index = at + 1
        while index < close {
            if isName(index), !isToken(index + 1, ","), !isToken(index + 1, "."), index + 1 < close {
                // `names []int`, not `List[int]`.
                let bracket = closers[index + 1]
                let isGeneric = isToken(index + 1, "[") && (bracket + 1 == close || isToken(bracket + 1, ","))
                if !isGeneric {
                    return true
                }
            }
            while index < close, !isToken(index, ",") {
                index = max(index, closer(of: index)) + 1
            }
            index += 1
        }
        return false
    }

    /// The bracket that closes the one at `index`, or `index` itself when there is none.
    private func closer(of index: Int) -> Int {
        let isOpen = ["(", "[", "{"].contains(token(index).text) && token(index).kind == .sign
        return isOpen ? closers[index] : index
    }

    /// `[K comparable, V int | ~string]`.
    private mutating func typeParameters() {
        enclosed { go in
            go.names(.type)
            go.constraint()
            go.take(if: ",")
        }
    }
}
