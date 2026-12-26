/// Java's declarations and statements.
extension NCodeJava {
    /// One declaration or statement, or a piece of one: the caller goes on with whatever is left.
    mutating func item(inClass: Bool) {
        let start = at
        head()
        guard peek().kind == .word || isNext("<") || isNext("@interface") else {
            if isNext("{") {
                block(inClass: false)
            } else if isNext(";") {
                take()
            } else {
                expression()
            }
            return
        }
        switch peek().text {
        case "class", "interface", "enum", "@interface": definition()
        case "package", "import", "requires", "exports", "opens", "uses", "provides": directive()
        case "<":
            typeParameters()
            annotations()
            declaration(inClass: true)
        default:
            if inClass || at > start {
                declaration(inClass: inClass)
            } else {
                statement()
            }
        }
    }

    /// Annotations and modifiers. `default:` and `synchronized (` are statements.
    private mutating func head() {
        while !done {
            annotations()
            let isStatement = isNext(":", 1) || isNext("(", 1)
            guard peek().kind == .word, Self.modifiers.contains(peek().text), !isStatement else {
                return
            }
            take()
        }
    }

    /// `java.util.*;`.
    private mutating func directive() {
        while !done, !isNext(";") {
            if isNext("*") {
                takeBare()
            } else {
                take()
            }
        }
        take(if: ";")
    }

    private mutating func block(inClass: Bool) {
        if isNext("{") {
            enclosed { $0.item(inClass: inClass) }
        }
    }

    private mutating func definition() {
        let kind = peek().text
        take()
        if isName(at) {
            take(kind == "@interface" ? .plain : .function)
        }
        typeParameters()
        while isNext("extends") || isNext("implements") {
            take()
            types()
        }
        if kind == "enum", isNext("{") {
            constants()
        } else {
            let last = methodInk
            // An annotation's parts are no methods to the web.
            methodInk = kind == "@interface" ? .plain : .function
            block(inClass: true)
            methodInk = last
        }
    }

    /// Types with commas between them.
    private mutating func types() {
        repeat {
            type()
        } while take(if: ",")
    }

    /// An enum's constants, and what comes after them as in a class.
    private mutating func constants() {
        var areOver = false
        enclosed { java in
            if areOver {
                java.item(inClass: true)
                return
            }
            java.annotations()
            if java.isName(java.at) {
                java.take(.function)
                java.arguments()
                java.block(inClass: true)
            }
            areOver = java.isNext(";")
            java.take()
        }
    }

    /// A method, a constructor, fields or variables.
    private mutating func declaration(inClass: Bool) {
        if !inClass, isNext("var"), isName(at + 1) {
            take(.keyword)
            variables()
            return
        }
        if inClass, isName(at), isNext("(", 1) {
            take(.function)
        } else {
            guard let stop = typeEnd(at), token(stop).kind == .word else {
                statement()
                return
            }
            type()
            guard isName(at) else {
                return
            }
            guard inClass, isNext("(", 1) else {
                variables()
                return
            }
            take(methodInk)
        }
        parameters()
        dimensions()
        if take(if: "throws") {
            types()
        }
        if take(if: "default") {
            value()
        }
        block(inClass: false)
        take(if: ";")
    }

    private mutating func dimensions() {
        while isNext("["), isNext("]", 1) {
            take()
            take()
        }
    }

    /// `name = value, other;`.
    private mutating func variables() {
        while isName(at) {
            take(.function)
            dimensions()
            if take(if: "=") {
                initializer()
            }
            guard take(if: ",") else {
                break
            }
        }
        take(if: ";")
    }

    private mutating func initializer() {
        if isNext("{") {
            enclosed { $0.value() }
        } else {
            expression()
        }
    }

    /// `(final int a, String... b)`.
    mutating func parameters() {
        guard isNext("(") else {
            return
        }
        enclosed { java in
            java.head()
            java.type()
            java.take(if: "...")
            if java.isName(java.at) {
                java.take(.function)
                java.dimensions()
            }
            java.take(if: ",")
        }
    }

    // MARK: Statements

    private mutating func statement() {
        guard peek().kind == .word else {
            expression()
            return
        }
        let word = peek().text
        switch word {
        case "if", "while", "switch", "synchronized":
            take()
            group()
            if word == "switch" {
                block(inClass: false)
            }
        case "for", "try":
            take()
            if isNext("(") {
                enclosed { $0.part() }
            }
        case "catch":
            take()
            if isNext("(") {
                caught()
            }
        case "else", "do", "finally": take()
        case "return", "throw", "assert":
            take()
            expression()
            if take(if: ":") {
                expression()
            }
        case "case":
            take()
            expression()
            take(if: ":")
        case "default":
            take()
            take(if: ":")
        case "break", "continue":
            take()
            if isName(at) {
                take(.property)
            }
        default: simple()
        }
    }

    private mutating func simple() {
        if isName(at), isNext(":", 1) {
            take(.property)
            take()
        } else if isNext("var"), isName(at + 1) {
            take(.keyword)
            variables()
        } else if let stop = typeEnd(at), isName(stop), isDeclared(stop) {
            type()
            variables()
        } else {
            expression()
        }
    }

    /// Whether the name at `index` is followed by what follows a new variable.
    private func isDeclared(_ index: Int) -> Bool {
        let next = token(index + 1)
        return next.kind == .end || (next.kind == .sign && ["=", ";", ",", ":", "[", ")"].contains(next.text))
    }

    /// `(expression)`.
    private mutating func group() {
        if isNext("(") {
            enclosed { $0.expression() }
        }
    }

    /// A part of a `for` or of what a `try` opens.
    private mutating func part() {
        head()
        simple()
        if take(if: ":") {
            expression()
        }
        _ = take(if: ";") || take(if: ",")
    }

    /// `(IOException | SQLException error)`.
    private mutating func caught() {
        enclosed { java in
            java.head()
            repeat {
                java.type()
            } while java.takeBare(if: "|")
            if java.isName(java.at) {
                java.take(.function)
            }
        }
    }
}
