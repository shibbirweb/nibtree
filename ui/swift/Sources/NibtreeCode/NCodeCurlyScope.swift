/// The brackets and statements that are open in Kotlin or C#, as CodeMirror's `clike` keeps them. They decide whether a
/// name is a definition.
struct NCodeCurlyScope {
    private enum Bracket {
        case top, statement, brace, square, round
    }

    private struct Context {
        var bracket: Bracket
        var isNamespace = false
        /// Only namespaces around it, no other braces.
        var isTop = true
    }

    private var contexts = [Context(bracket: .top)]

    private var last: Context { contexts[contexts.count - 1] }
    private var inside: Bracket { last.bracket }

    var isTop: Bool { last.isTop }

    /// Opens and closes brackets and statements with the token that was read. `mark` is its bracket or mark.
    mutating func read(
        _ mark: NCodeLetter?, startsStatement: Bool, hasStatements: Bool, _ stream: NCodeStream
    ) {
        switch mark {
        case ";", ":":
            endStatements()
        case "," where endsWithComment(stream):
            endStatements()
        case "{":
            contexts.append(Context(bracket: .brace, isTop: last.isNamespace && last.isTop))
        case "[":
            contexts.append(Context(bracket: .square, isTop: last.isTop))
        case "(":
            contexts.append(Context(bracket: .round, isTop: last.isTop))
        case "}":
            endStatements()
            if inside == .brace {
                contexts.removeLast()
            }
            endStatements()
        case "]" where inside == .square, ")" where inside == .round:
            contexts.removeLast()
        default:
            let isFree = inside == .brace || inside == .top || (inside == .statement && startsStatement)
            if isFree, hasStatements {
                contexts.append(
                    Context(bracket: .statement, isNamespace: stream.current == "namespace", isTop: last.isTop))
            }
        }
    }

    private mutating func endStatements() {
        while inside == .statement {
            contexts.removeLast()
        }
    }

    /// Whether nothing but a comment comes after the comma.
    private func endsWithComment(_ stream: NCodeStream) -> Bool {
        let next = stream.skip(from: stream.spot, while: \.isSpace)
        return next == stream.end || (stream.letter(next) == "/" && stream.letter(next + 1) == "/")
    }
}
