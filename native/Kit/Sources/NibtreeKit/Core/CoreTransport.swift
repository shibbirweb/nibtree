import Foundation

/// A command on its way to the core.
public struct CoreCall: Sendable, Equatable {
    public let callId: UInt64
    public let windowLabel: String
    public let command: String
    /// A JSON object, or empty.
    public let arguments: Data
    /// A `RawBody`, or empty.
    public let raw: Data
}

/// Which windows an event is for.
public enum CoreTarget: Sendable, Equatable {
    case all
    case window(String)
    case allBut(String)

    func includes(_ windowLabel: String) -> Bool {
        switch self {
        case .all: true
        case .window(let label): label == windowLabel
        case .allBut(let label): label != windowLabel
        }
    }
}

/// Gets what the core sends, on the core's own threads and on several at once.
public protocol CoreReceiver: AnyObject, Sendable {
    /// The answer to a call: its result, or with `succeeded` false an error `{ kind, message }`.
    func receiveReply(callId: UInt64, succeeded: Bool, json: Data)
    func receiveEvent(_ event: CoreEvent, for target: CoreTarget)
    func receiveMessage(_ message: CoreMessage, channelId: UInt32)
}

/// The way to the core. `RustCore` is the real one; tests of the client's own rules use another.
public protocol CoreTransport: Sendable {
    /// False when it runs already or cannot start.
    func start(_ receiver: any CoreReceiver) -> Bool
    /// Returns at once. Calls start in the order they are made.
    func call(_ call: CoreCall)
    func releaseWindow(_ windowLabel: String)
    /// May take a few seconds. Returns the program's exit code.
    func shutdown() -> Int32
}
