/// The declarations and statements of C and C++.
extension NCodeCpp {
    /// One declaration or statement, or a piece of one: the caller goes on with whatever is left.
    mutating func item(inClass: Bool) {
        attributes()
        guard peek().kind == .word else {
            if isNext("{") {
                block()
            } else if isNext(";") {
                take()
            } else if inClass, isNext("~") || isNext("::") {
                declaration(inClass: true)
            } else {
                simple(inClass: inClass)
            }
            return
        }
        switch peek().text {
        case "template": template()
        case "using": using()
        case "namespace": namespace()
        case "struct", "class", "union", "enum": definition(inClass: inClass)
        case "typedef": typedef()
        case "friend", "export": take()
        case "extern" where peek(1).kind == .string:
            take()
            take()
        case "public", "private", "protected":
            take()
            take(if: ":")
        case "concept", "module", "import":
            take()
            simple(inClass: false)
        default:
            if !statement() {
                simple(inClass: inClass)
            }
        }
    }

    mutating func block() {
        if isNext("{") {
            enclosed { $0.item(inClass: false) }
        }
    }

    /// `[[nodiscard]]`.
    private mutating func attributes() {
        while isNext("["), isNext("[", 1) {
            enclosed { $0.take() }
        }
    }

    // MARK: Declarations

    /// `template <typename T, int N = 4>`.
    private mutating func template() {
        take()
        guard isNext("<"), let stop = listEnd(at) else {
            return
        }
        takeBare()
        while at < stop - 1, !done {
            let before = at
            if isNext("typename") || isNext("class") {
                take()
                take(if: "...")
                if isName(at) {
                    take(.type)
                }
                if take(if: "=") {
                    type()
                    pointers()
                }
            } else {
                parameter(before: stop - 1)
            }
            take(if: ",")
            if at == before {
                take()
            }
        }
        takeBare()
        if take(if: "requires") {
            expression(isInList: true)
        }
    }

    private mutating func using() {
        take()
        if isName(at), isNext("=", 1) {
            take(.type)
            take()
            type()
            pointers()
            parameters()
        } else {
            _ = take(if: "namespace") || take(if: "enum")
            path(last: .plain)
        }
        take(if: ";")
    }

    private mutating func namespace() {
        take()
        while isName(at) || isNext("::") || isNext("inline") {
            take()
        }
        if take(if: "=") {
            path(last: .plain)
        }
        block()
    }

    /// A class or an enum, with its body when it has one, and what is declared with it.
    private mutating func definition(inClass: Bool) {
        let isEnum = isNext("enum")
        let start = at
        take()
        _ = take(if: "class") || take(if: "struct")
        attributes()
        let end = pathEnd(at) ?? at
        guard isToken(end, "{") || isToken(end, ":") || isToken(end, ";") || isToken(end, "final") else {
            at = start
            simple(inClass: inClass)
            return
        }
        path(last: .type)
        take(if: "final")
        if take(if: ":") {
            bases()
        }
        guard isNext("{") else {
            take(if: ";")
            return
        }
        if isEnum {
            enclosed { code in
                code.expression()
                _ = code.take(if: "=") || code.take(if: ",")
            }
        } else {
            enclosed { $0.item(inClass: true) }
        }
        declarators(inClass ? .member : .variable)
    }

    /// `public Base, private std::vector<int>`, or the type under an enum.
    private mutating func bases() {
        while !done, !isNext("{"), !isNext(";") {
            let before = at
            type()
            if at == before {
                take()
            }
        }
    }

    private mutating func typedef() {
        take()
        if isNext("struct") || isNext("union") || isNext("enum"), isToken(pathEnd(at + 1) ?? at + 1, "{") {
            let isEnum = isNext("enum")
            take()
            path(last: .type)
            enclosed { code in
                if isEnum {
                    code.expression()
                    _ = code.take(if: "=") || code.take(if: ",")
                } else {
                    code.item(inClass: true)
                }
            }
        } else {
            type()
        }
        declarators(.type)
    }

    // MARK: Statements

    /// A statement that starts with a word of its own; false for another word.
    private mutating func statement() -> Bool {
        let word = peek().text
        switch word {
        case "if", "while", "switch", "for":
            take()
            take(if: "constexpr")
            if isNext("(") {
                enclosed { code in
                    code.simple(inClass: false)
                    code.take(if: ":")
                }
            }
        case "catch":
            take()
            parameters()
        case "else", "do", "try": take()
        case "return", "throw", "co_return", "co_yield":
            take()
            simple(inClass: false, isValue: true)
        case "case":
            take()
            expression()
            take(if: ":")
        case "default":
            take()
            take(if: ":")
        case "break", "continue": take()
        case "goto":
            take()
            if isName(at) {
                take(.property)
            }
        default:
            guard isName(at), isNext(":", 1) else {
                return false
            }
            take(.property)
            take()
        }
        return true
    }

    /// A declaration, or an expression with commas in it. `isValue`: only the latter.
    mutating func simple(inClass: Bool, isValue: Bool = false) {
        if !isValue, isDeclaration(inClass: inClass) {
            declaration(inClass: inClass)
            return
        }
        repeat {
            expression()
        } while take(if: ",")
        take(if: ";")
    }

    /// A type and a name after it, or a function without a type: a constructor.
    private func isDeclaration(inClass: Bool) -> Bool {
        var start = at
        while isQualifier(start) {
            start += 1
        }
        if isToken(start, "operator") || (start > at && isToken(start, "(")) {
            return true
        }
        let isOperatorPath = pathEnd(start).map { isToken($0, "::") && !isName($0 + 1) } ?? false
        if isOperatorPath {
            return true
        }
        if isConstructor(start, inClass: inClass) {
            return true
        }
        guard let end = typeEnd(at) else {
            return false
        }
        let name = afterPointers(end)
        if isToken(name, "("), isToken(name + 1, "*"), isName(name + 2), isBuiltIn(start) {
            // `void (*handler)(int)`.
            return true
        }
        if isToken(name, "["), isToken(end - 1, "auto") || isToken(end - 1, "const") || isToken(name - 1, "&") {
            return true
        }
        return isName(name) || isToken(name, "operator") || isToken(name, "...")
    }

    /// `Point(int x)` in its class, or `Point::Point(int x) {` out of it.
    private func isConstructor(_ start: Int, inClass: Bool) -> Bool {
        if inClass {
            return (isToken(start, "~") && isName(start + 1)) || (isName(start) && isToken(start + 1, "("))
        }
        guard let end = pathEnd(start), end > start + 1, isToken(end, "("), isToken(end - 2, "::") else {
            return false
        }
        let after = closers[end] + 1
        return isToken(after, "{") || isToken(after, ":") || isToken(after, "noexcept")
    }

    /// `Type name = value, *other;` or a function with its body.
    mutating func declaration(inClass: Bool) {
        while isQualifier(at) {
            take()
        }
        let isBare = isNext("operator") || isNext("~") || isConstructor(at, inClass: inClass)
        let isPath = pathEnd(at).map { isToken($0, "::") && !isName($0 + 1) } ?? false
        if !isBare, !isPath {
            type()
            while isQualifier(at) {
                take()
            }
        }
        declarators(inClass ? .member : .variable)
    }
}
