/// A command's arguments, with the names `src/lib/api.ts` gives them: `["repoPath": repoPath, "knownHash": nil]`. A
/// value is anything `Encodable`; nil is sent as null.
public struct CoreArguments: Encodable, Sendable, ExpressibleByDictionaryLiteral {
    public typealias Value = (any Encodable & Sendable)?

    private var values: [String: Value]

    public init(dictionaryLiteral elements: (String, Value)...) {
        values = Dictionary(elements, uniquingKeysWith: { _, last in last })
    }

    /// The same arguments with one more.
    func adding(_ value: String, as name: String) -> CoreArguments {
        var arguments = self
        arguments.values.updateValue(value, forKey: name)
        return arguments
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: Name.self)
        for (name, value) in values {
            if let value {
                try container.encode(value, forKey: Name(stringValue: name))
            } else {
                try container.encodeNil(forKey: Name(stringValue: name))
            }
        }
    }

    private struct Name: CodingKey {
        let stringValue: String
        var intValue: Int? { nil }

        init(stringValue: String) {
            self.stringValue = stringValue
        }

        init?(intValue: Int) {
            return nil
        }
    }
}
