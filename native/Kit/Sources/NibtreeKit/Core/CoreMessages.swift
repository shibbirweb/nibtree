import Foundation

/// Something the core tells windows without being asked.
public struct CoreEvent: Sendable, Equatable {
    /// As in `src/lib/api.ts`, `repo-changed` for example.
    public let name: String
    /// The payload as JSON.
    public let json: Data
    /// Every window hears it, not only the one it was sent to.
    public internal(set) var isForAll = false

    public init(name: String, json: Data) {
        self.name = name
        self.json = json
    }

    public func payload<Payload: Decodable>(as type: Payload.Type) throws -> Payload {
        do {
            return try CoreJSON.decode(type, from: json)
        } catch {
            throw CoreError.badReply(to: name, error)
        }
    }
}

/// One message of a command's stream: JSON, or bytes such as a terminal's output.
public enum CoreMessage: Sendable, Equatable {
    case json(Data)
    case raw(Data)
}

/// A command that sends messages while it runs.
public struct CoreStream<Reply: Sendable>: Sendable {
    /// For one reader. They come in the core's order and end with the reply, unless the command keeps its stream.
    public let messages: AsyncStream<CoreMessage>
    public let reply: Task<Reply, any Error>
}
