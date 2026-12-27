import Foundation

/// A tool that a window answers: how the core lists it, and what it does, side by side, so that none is listed without
/// one.
public struct McpTool: Sendable {
    public typealias Work = @MainActor @Sendable (McpWindow, McpArguments) async throws -> JSONValue

    public enum Effect: Sendable {
        /// It only looks, or changes what is on the screen.
        case reads
        case writes
        /// It can lose work, so it is off until someone turns it on.
        case destroys
    }

    public let definition: McpUiTool
    let work: Work

    public var name: String { definition.name }

    public init(
        _ name: String, _ title: String, in category: String, _ effect: Effect, _ about: String,
        _ schema: JSONValue = McpSchema.object([:]), work: @escaping Work
    ) {
        definition = McpUiTool(
            name: name, title: title, description: about, category: category, readOnly: effect == .reads,
            destructive: effect == .destroys, inputSchema: schema)
        self.work = work
    }
}

/// The tools of a window (`src/lib/mcp/toolDefs.ts`). A part of the plan that brings what a tool needs adds it here.
public enum McpTools {
    /// How many paths one call takes.
    public static let mostPaths = 1000

    public static let all = window + editor + files
}

extension JSONValue {
    /// Null without a text.
    static func maybe(_ text: String?) -> JSONValue {
        text.map { .string($0) } ?? .null
    }

    static func count(_ number: Int) -> JSONValue {
        .number(Double(number))
    }

    /// As an agent reads it, the keys by the alphabet.
    var readable: String {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        return (try? encoder.encode(self)).map { String(decoding: $0, as: UTF8.self) } ?? ""
    }
}
