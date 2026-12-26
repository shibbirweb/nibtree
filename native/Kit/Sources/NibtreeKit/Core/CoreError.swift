import Foundation

/// Why a command did not answer: the core's own error, or one of this client's.
public struct CoreError: Error, Codable, Hashable, Sendable {
    public enum Kind: CoreWord {
        case git
        case io
        /// A git command ended with an error; the message is what it printed.
        case command
        case invalid
        case unknown(String)

        public static let known: [Kind] = [.git, .io, .command, .invalid]

        public var word: String {
            switch self {
            case .git: "git"
            case .io: "io"
            case .command: "command"
            case .invalid: "invalid"
            case .unknown(let word): word
            }
        }
    }

    public let kind: Kind
    public let message: String

    public init(kind: Kind, message: String) {
        self.kind = kind
        self.message = message
    }

    /// The client was shut down, or let go, before the answer came.
    public static let closed = CoreError(kind: .unknown("closed"), message: "Nibtree is closing")
    /// The core runs already, or could not start.
    public static let notStarted = CoreError(kind: .unknown("notStarted"), message: "The core could not start")

    /// An answer that is not what this app expects: a bug, so the message says where.
    static func badReply(to command: String, _ error: any Error) -> CoreError {
        CoreError(kind: .unknown("badReply"), message: "Unexpected reply to \(command): \(error)")
    }
}

extension CoreError: LocalizedError {
    public var errorDescription: String? { message }
}
