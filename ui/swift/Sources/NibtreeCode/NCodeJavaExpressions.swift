/// Java's expressions.
extension NCodeJava {
    mutating func arguments() {
        if isNext("(") {
            enclosed { java in
                java.expression()
                java.take(if: ",")
            }
        }
    }

    /// One expression, up to a comma, a semicolon, a closing bracket or a colon that is no condition's.
    mutating func expression() {
        var (conditions, afterValue) = (0, false)
        while !done {
            let next = peek()
            guard next.kind == .sign else {
                afterValue = next.kind == .word ? operand(next.text) : true
                if next.kind != .word {
                    take()
                }
                continue
            }
            switch next.text {
            case ",", ";", ")", "]", "}", "{": return
            case "(":
                if afterValue {
                    arguments()
                } else {
                    afterValue = parenthesized()
                }
            case "[":
                enclosed { $0.expression() }
                afterValue = true
            case "?":
                take()
                conditions += 1
                afterValue = false
            case ":":
                guard conditions > 0 else {
                    return
                }
                take()
                conditions -= 1
                afterValue = false
            case ".":
                take()
                if isNext("<"), let stop = listEnd(at) {
                    typed(to: stop)
                }
                if isName(at) {
                    take()
                    afterValue = true
                }
            case "::":
                take()
                if peek().kind == .word {
                    take()
                }
                afterValue = true
            case "->":
                take()
                body()
                return
            case "@" where peek(1).kind == .word: annotations()
            default:
                take()
                afterValue = false
            }
        }
    }

    /// What a lambda does.
    private mutating func body() {
        if isNext("{") {
            enclosed { $0.item(inClass: false) }
        } else {
            expression()
        }
    }

    /// A word of an expression and what belongs to it. Whether it is a value.
    private mutating func operand(_ word: String) -> Bool {
        if word == "new" {
            take()
            creation()
            return true
        }
        if word == "instanceof" {
            take()
            take(if: "final")
            type()
            if isName(at) {
                take()
            }
            return true
        }
        if isName(at), isNext("->", 1) {
            take(.function)
            return false
        }
        if let stop = typeEnd(at), isToken(stop, "::") || (isToken(stop, ".") && isToken(stop + 1, "class")) {
            // `names::add` is a value's, `String::length` a type's; `Order.class` is only a name to the web.
            let isValue = isPath(to: stop) && (isToken(stop, ".") || !startsUpper(at, before: stop))
            if !isValue {
                typed(to: stop)
                return true
            }
        }
        let isValue = isName(at) || ["this", "super", "null", "true", "false", "class"].contains(word)
        take()
        return isValue
    }

    /// Only names and dots.
    private func isPath(to stop: Int) -> Bool {
        (at..<stop).allSatisfy { isName($0) || isToken($0, ".") }
    }

    private func startsUpper(_ index: Int, before stop: Int) -> Bool {
        guard stop == index + 1, let first = token(index).text.utf8.first else {
            return false
        }
        return (UInt8(ascii: "A")...UInt8(ascii: "Z")).contains(first)
    }

    /// `ArrayList<>(4)`, `int[] {1, 2}` or `Base() { ... }` after `new`.
    private mutating func creation() {
        annotations()
        guard let stop = typeEnd(at) else {
            return
        }
        typed(to: stop)
        while isNext("[") {
            enclosed { $0.expression() }
        }
        if isNext("{") {
            enclosed { $0.value() }
            return
        }
        arguments()
        if isNext("{") {
            enclosed { $0.item(inClass: true) }
        }
    }

    /// A lambda's parameters, a cast, or an expression in parentheses. Whether it is a value.
    private mutating func parenthesized() -> Bool {
        let close = closers[at]
        if isToken(close + 1, "->") {
            let areNames = (at + 1..<max(at + 1, close)).allSatisfy { isName($0) || isToken($0, ",") }
            if areNames {
                enclosed { $0.take($0.isName($0.at) ? .function : .plain) }
            } else {
                parameters()
            }
            return false
        }
        if isCast(before: close) {
            enclosed { java in
                java.type()
                if java.isNext("&") {
                    java.takeBare()
                }
            }
            return false
        }
        enclosed { $0.expression() }
        return true
    }

    /// Whether the parentheses at hand hold a type and something to cast comes after them.
    private func isCast(before close: Int) -> Bool {
        guard var stop = typeEnd(at + 1) else {
            return false
        }
        while isToken(stop, "&"), let next = typeEnd(stop + 1) {
            stop = next
        }
        guard stop == close else {
            return false
        }
        let next = token(close + 1)
        switch next.kind {
        case .word: return next.text != "instanceof"
        case .number, .string: return true
        case .sign:
            let isSure = Self.primitives.contains(token(at + 1).text) || startsUpper(at + 1, before: close)
            return ["(", "!", "~"].contains(next.text) || (isSure && ["+", "-", "++", "--"].contains(next.text))
        default: return false
        }
    }
}
