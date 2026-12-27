/// The words and numbers of Kotlin and C#: what `mode/clike.js` gives `clike` for each.
struct NCodeCurlyLanguage: Sendable {
    let isKotlin: Bool
    let keywords: Set<String>
    let types: Set<String>
    /// Start a statement of their own.
    let blockWords: Set<String>
    /// The name after them is a definition.
    let defining: Set<String>
    let atoms: Set<String>

    /// A type before a name and a bracket make a definition.
    var typeFirst: Bool { !isKotlin }
    var hasStatements: Bool { !isKotlin }

    /// The end of the number at `start`, whose first letter is a digit or a dot; nil for a dot without digits.
    func numberEnd(_ stream: NCodeStream, from start: Int) -> Int? {
        func isPart(_ letter: NCodeLetter) -> Bool {
            letter.isDigit || (isKotlin && letter == "_")
        }
        let first = stream.letter(start)
        if first == "0", let base = stream.letter(start + 1) {
            if base.isEither("x") {
                let stop = stream.skip(from: start + 2) { $0.isHex || (isKotlin && $0 == "_") }
                if stop > start + 2 {
                    return suffixEnd(stream, from: stop)
                }
            } else if base.isEither("b") {
                let stop = stream.skip(from: start + 2) { $0 == "0" || $0 == "1" || (isKotlin && $0 == "_") }
                if stop > start + 2 {
                    return suffixEnd(stream, from: stop)
                }
            }
        }
        var stop = stream.skip(from: start, while: isPart)
        if stream.letter(stop) == "." {
            let fraction = stream.skip(from: stop + 1, while: \.isDigit)
            if fraction > stop + 1 || (!isKotlin && stop > start) {
                stop = fraction
            }
        }
        guard stop > start else {
            return nil
        }
        if let letter = stream.letter(stop), letter.isEither("e") {
            let sign = stream.letter(stop + 1)
            let digits = sign == "+" || sign == "-" ? stop + 2 : stop + 1
            let end = stream.skip(from: digits, while: isPart)
            stop = end > digits ? end : stop
        }
        return suffixEnd(stream, from: stop)
    }

    /// `u`, `l` or `f`, and `ll` in C# or `ul` in Kotlin.
    private func suffixEnd(_ stream: NCodeStream, from start: Int) -> Int {
        guard let letter = stream.letter(start) else {
            return start
        }
        if letter.isEither(isKotlin ? "u" : "l") {
            return stream.letter(start + 1)?.isEither("l") == true ? start + 2 : start + 1
        }
        return letter.isEither("u") || letter.isEither("l") || letter.isEither("f") ? start + 1 : start
    }
}

extension NCodeCurlyLanguage {
    static let kotlin = NCodeCurlyLanguage(
        isKotlin: true,
        // The web has `!in` and `as?` too, which its reader never gives as one word.
        keywords: [
            "package", "as", "typealias", "class", "interface", "this", "super", "val", "operator", "var", "fun", "for",
            "is", "in", "This", "throw", "return", "annotation", "break", "continue", "object", "if", "else", "while",
            "do", "try", "when", "file", "import", "where", "by", "get", "set", "abstract", "enum", "open", "inner",
            "override", "private", "public", "internal", "protected", "catch", "finally", "out", "final", "vararg",
            "reified", "dynamic", "companion", "constructor", "init", "sealed", "field", "property", "receiver",
            "param", "sparam", "lateinit", "data", "inline", "noinline", "tailrec", "external", "crossinline", "const",
            "infix", "suspend", "actual", "expect", "setparam",
        ],
        types: [
            "Boolean", "Byte", "Character", "CharSequence", "Class", "ClassLoader", "Cloneable", "Comparable",
            "Compiler", "Double", "Exception", "Float", "Integer", "Long", "Math", "Number", "Object", "Package",
            "Pair", "Process", "Runtime", "Runnable", "SecurityManager", "Short", "StackTraceElement", "StrictMath",
            "String", "StringBuffer", "System", "Thread", "ThreadGroup", "ThreadLocal", "Throwable", "Triple", "Void",
            "Annotation", "Any", "BooleanArray", "ByteArray", "Char", "CharArray", "DeprecationLevel", "DoubleArray",
            "Enum", "FloatArray", "Function", "Int", "IntArray", "Lazy", "LazyThreadSafetyMode", "LongArray", "Nothing",
            "ShortArray", "Unit",
        ],
        blockWords: [],
        defining: ["class", "val", "var", "object", "interface", "fun"],
        atoms: ["true", "false", "null"])

    static let csharp = NCodeCurlyLanguage(
        isKotlin: false,
        keywords: [
            "abstract", "as", "async", "await", "base", "break", "case", "catch", "checked", "class", "const",
            "continue", "default", "delegate", "do", "else", "enum", "event", "explicit", "extern", "finally", "fixed",
            "for", "foreach", "goto", "if", "implicit", "in", "init", "interface", "internal", "is", "lock",
            "namespace", "new", "operator", "out", "override", "params", "private", "protected", "public", "readonly",
            "record", "ref", "required", "return", "sealed", "sizeof", "stackalloc", "static", "struct", "switch",
            "this", "throw", "try", "typeof", "unchecked", "unsafe", "using", "virtual", "void", "volatile", "while",
            "add", "alias", "ascending", "descending", "dynamic", "from", "get", "global", "group", "into", "join",
            "let", "orderby", "partial", "remove", "select", "set", "value", "var", "yield",
        ],
        types: [
            "Action", "Boolean", "Byte", "Char", "DateTime", "DateTimeOffset", "Decimal", "Double", "Func", "Guid",
            "Int16", "Int32", "Int64", "Object", "SByte", "Single", "String", "Task", "TimeSpan", "UInt16", "UInt32",
            "UInt64", "bool", "byte", "char", "decimal", "double", "short", "int", "long", "object", "sbyte", "float",
            "string", "ushort", "uint", "ulong",
        ],
        blockWords: [
            "catch", "class", "do", "else", "finally", "for", "foreach", "if", "struct", "switch", "try", "while",
        ],
        defining: ["class", "interface", "namespace", "record", "struct", "var"],
        atoms: ["true", "false", "null"])
}
