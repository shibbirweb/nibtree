/// The parts of JSON Schema that the tools describe their arguments with.
public enum McpSchema {
    /// No other argument is allowed.
    public static func object(_ properties: [String: JSONValue], needs: [String] = []) -> JSONValue {
        .object([
            "type": .string("object"), "properties": .object(properties), "required": .texts(needs),
            "additionalProperties": .bool(false),
        ])
    }

    public static func text(_ about: String, least: Int? = nil, most: Int? = nil) -> JSONValue {
        make("string", about, ["minLength": number(least), "maxLength": number(most)])
    }

    public static func word(_ about: String, of words: [String]) -> JSONValue {
        make("string", about, ["enum": .texts(words)])
    }

    public static func path(_ about: String) -> JSONValue {
        text(about, least: 1)
    }

    public static func paths(_ about: String) -> JSONValue {
        make(
            "array", about,
            [
                "items": .object(["type": .string("string"), "minLength": .number(1)]), "minItems": .number(1),
                "maxItems": number(McpTools.mostPaths),
            ])
    }

    public static func whole(_ about: String, least: Int, most: Int? = nil) -> JSONValue {
        make("integer", about, ["minimum": number(least), "maximum": number(most)])
    }

    public static func flag(_ about: String, usual: Bool) -> JSONValue {
        make("boolean", about, ["default": .bool(usual)])
    }

    private static func make(_ type: String, _ about: String, _ rest: [String: JSONValue?]) -> JSONValue {
        let known: [String: JSONValue] = ["type": .string(type), "description": .string(about)]
        return .object(known.merging(rest.compactMapValues { $0 }) { first, _ in first })
    }

    private static func number(_ count: Int?) -> JSONValue? {
        count.map { .number(Double($0)) }
    }
}
