// How a value of the settings files is checked: the `pick...` functions of `src/lib/stores/settingsData.ts`. A file may
// be written by hand or by another version, so a value that does not fit gives its default, or the nearest one that
// does.

extension JSONValue {
    var bool: Bool? {
        if case .bool(let value) = self { value } else { nil }
    }

    var number: Double? {
        if case .number(let value) = self, value.isFinite { value } else { nil }
    }

    var text: String? {
        if case .string(let value) = self { value } else { nil }
    }

    var items: [JSONValue]? {
        if case .array(let value) = self { value } else { nil }
    }

    var fields: [String: JSONValue]? {
        if case .object(let value) = self { value } else { nil }
    }

    /// The texts of a list; whatever else is in it is left out.
    var texts: [String] {
        (items ?? []).compactMap(\.text)
    }

    static func texts(_ values: [String]) -> JSONValue {
        .array(values.map { .string($0) })
    }
}

/// A set of words that a settings file may hold for a key.
public protocol SettingWord: RawRepresentable, CaseIterable, Hashable, Sendable where RawValue == String {}

enum SettingValues {
    static func clamped<Value: Comparable>(_ value: Value, to range: ClosedRange<Value>) -> Value {
        min(range.upperBound, max(range.lowerBound, value))
    }

    /// JavaScript's `Math.round`: a half goes up, also below zero.
    static func rounded(_ value: Double) -> Double {
        (value + 0.5).rounded(.down)
    }

    /// The nearest step, so 1.5499999 is kept as 1.55.
    static func rounded(_ value: Double, toStep step: Double) -> Double {
        rounded(rounded(value / step) * step * 100) / 100
    }

    /// A whole number in the range.
    static func whole(_ value: JSONValue, in range: ClosedRange<Int>) -> Int? {
        // As doubles: a number from a file may be larger than any `Int`.
        value.number.map { Int(clamped(rounded($0), to: Double(range.lowerBound)...Double(range.upperBound))) }
    }

    /// 0 is no limit, 1 a single tab, anything else the number of file tabs (`tabLimit.ts`).
    static func tabLimit(_ value: JSONValue) -> Int? {
        guard let number = value.number.map({ rounded($0) }), number > 0 else {
            return nil
        }
        return number == 1 ? 1 : Int(clamped(number, to: 2...100))
    }

    /// The column of the right margin line, or 0 for none.
    static func rulerColumn(_ value: JSONValue) -> Int? {
        guard let number = value.number, rounded(number) > 0 else {
            return nil
        }
        return whole(value, in: 1...500)
    }

    /// A port typed as text or as a number; nil when it is not a whole one in the range.
    static func port(_ value: JSONValue) -> Int? {
        let typed = value.text.flatMap { Double(trimmed($0)) }
        guard let port = value.number ?? typed, port == port.rounded(), (1024...65535).contains(port) else {
            return nil
        }
        return Int(port)
    }

    /// A shell is a path; an empty text means the login shell.
    static func shell(_ value: JSONValue) -> String? {
        guard let shell = value.text.map({ trimmed($0) }), !shell.isEmpty, shell.utf16.count <= 1024,
            !shell.unicodeScalars.contains("\0")
        else {
            return nil
        }
        return shell
    }

    /// `a-z` first, then as well digits and the one other character: an agent's id or the name of a tool.
    static func isName(_ text: String, with other: Unicode.Scalar, most: Int) -> Bool {
        let scalars = text.unicodeScalars
        guard let first = scalars.first, ("a"..."z").contains(first), scalars.count <= most else {
            return false
        }
        return scalars.allSatisfy { ("a"..."z").contains($0) || ("0"..."9").contains($0) || $0 == other }
    }

    static func isAgentId(_ text: String) -> Bool {
        isName(text, with: "-", most: 40)
    }

    /// Extra arguments by agent id; blank ones are dropped.
    static func agentArguments(_ value: JSONValue) -> [String: String]? {
        value.fields?.compactMapValues(\.text).filter { agentId, arguments in
            isAgentId(agentId) && !trimmed(arguments).isEmpty && arguments.utf16.count <= 1000
        }
    }

    /// Tool switches by tool name, 300 at most: far more than there are tools.
    static func toolStates(_ value: JSONValue) -> [String: Bool]? {
        guard let states = value.fields?.compactMapValues(\.bool) else {
            return nil
        }
        let known = states.filter { isName($0.key, with: "_", most: 64) }.sorted { $0.key < $1.key }
        return Dictionary(uniqueKeysWithValues: known.prefix(300).map { ($0.key, $0.value) })
    }

    /// Folder names inside a repository, 20 at most.
    static func worktreeLinks(_ value: JSONValue) -> [String]? {
        guard value.items != nil else {
            return nil
        }
        let names = value.texts.map { trimmed($0) }.filter { name in
            !name.isEmpty && !name.contains("..") && name.utf16.count <= 200
        }
        return Array(names.prefix(20))
    }

    /// JavaScript's `trim`.
    static func trimmed(_ text: String) -> String {
        var rest = text.unicodeScalars[...]
        while let first = rest.first, isSpace(first) {
            rest.removeFirst()
        }
        while let last = rest.last, isSpace(last) {
            rest.removeLast()
        }
        return String(rest)
    }

    private static func isSpace(_ scalar: Unicode.Scalar) -> Bool {
        scalar == "\u{FEFF}" || (scalar.properties.isWhitespace && scalar != "\u{85}")
    }
}
