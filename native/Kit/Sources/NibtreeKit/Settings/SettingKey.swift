/// One key of `settings.json`: its default, and how the value in the file is checked. Read and set it with
/// `preferences[Preferences.wordWrap]`. (Not `PreferenceKey`: SwiftUI has one.)
public struct SettingKey<Value: Sendable>: SettingEntry {
    public let name: String
    public let fallback: Value
    /// The value a file's one stands for, or nil when it does not fit.
    let read: @Sendable (JSONValue) -> Value?
    let write: @Sendable (Value) -> JSONValue

    func value(of json: JSONValue?) -> Value {
        json.flatMap(read) ?? fallback
    }

    func checked(_ json: JSONValue?) -> JSONValue {
        write(value(of: json))
    }
}

/// A key of any type, for the list of all.
protocol SettingEntry: Sendable {
    var name: String { get }
    /// What is kept for the value in a file; the default for nil.
    func checked(_ json: JSONValue?) -> JSONValue
}

extension SettingKey where Value == Bool {
    init(_ name: String, _ fallback: Bool) {
        self.init(name: name, fallback: fallback, read: { $0.bool }, write: { .bool($0) })
    }
}

extension SettingKey where Value: SettingWord {
    init(_ name: String, _ fallback: Value) {
        self.init(
            name: name, fallback: fallback, read: { $0.text.flatMap { Value(rawValue: $0) } },
            write: { .string($0.rawValue) })
    }
}

extension SettingKey where Value == Double {
    /// `step` is what a value is rounded to.
    init(_ name: String, _ fallback: Double, in range: ClosedRange<Double>, step: Double? = nil) {
        self.init(
            name: name, fallback: fallback,
            read: { json in
                json.number.map { number in
                    let near = step.map { SettingValues.rounded(number, toStep: $0) } ?? number
                    return SettingValues.clamped(near, to: range)
                }
            },
            write: { .number($0) })
    }
}

extension SettingKey where Value == Int {
    init(_ name: String, _ fallback: Int, read: @escaping @Sendable (JSONValue) -> Int?) {
        self.init(name: name, fallback: fallback, read: read, write: { .number(Double($0)) })
    }

    /// A whole number, rounded and kept in the range.
    init(_ name: String, _ fallback: Int, in range: ClosedRange<Int>) {
        self.init(name, fallback) { SettingValues.whole($0, in: range) }
    }

    /// One of a few numbers.
    init(_ name: String, _ fallback: Int, of choices: [Int]) {
        self.init(name, fallback) { json in choices.first { Double($0) == json.number } }
    }
}

extension SettingKey where Value == String {
    init(_ name: String, _ fallback: String, read: @escaping @Sendable (JSONValue) -> String?) {
        self.init(name: name, fallback: fallback, read: read, write: { .string($0) })
    }
}

extension SettingKey where Value == JSONValue {
    /// Kept as it is in the file until the part of the plan that owns it checks it.
    init(_ name: String, unchecked fallback: JSONValue) {
        self.init(name: name, fallback: fallback, read: { $0 }, write: { $0 })
    }
}
