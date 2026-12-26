import Foundation

/// The Rust core for the rest of the app: commands with typed replies, events and streams. The commands themselves are
/// typed functions in `Commands/`, so a screen never writes a command's name.
public final class CoreClient: Sendable {
    /// The first window's label, as in the current app.
    public static let mainWindow = "main"

    private let link: CoreLink

    public init(transport: any CoreTransport = RustCore.shared) {
        link = CoreLink(transport: transport, inbox: CoreInbox())
    }

    /// Open calls and streams end with the client. A call in progress keeps it alive.
    deinit {
        link.inbox.close()
    }

    public func start() throws {
        guard link.transport.start(link.inbox) else {
            throw CoreError.notStarted
        }
    }

    // MARK: Commands

    /// Runs a command and waits for its reply, read outside the main actor. Cancelling the task does not stop the
    /// command: the core finishes it, its reply is dropped, and this throws `CancellationError` at once.
    public func call<Reply: Decodable & Sendable>(
        _ command: String, _ arguments: CoreArguments = [:], window: String = CoreClient.mainWindow
    ) async throws -> Reply {
        try await link.reply(command, arguments, window: window)
    }

    /// A command that only says that it is done.
    public func call(
        _ command: String, _ arguments: CoreArguments = [:], window: String = CoreClient.mainWindow
    ) async throws {
        _ = try await link.data(command, arguments, window: window)
    }

    /// A command that takes an editor's text (`rawBody` in `src/lib/api.ts`).
    public func callRaw<Reply: Decodable & Sendable>(
        _ command: String, _ arguments: CoreArguments, text: String, window: String = CoreClient.mainWindow
    ) async throws -> Reply {
        let body = try RawBody.data(arguments, text: text)
        let data = try await link.send(command, arguments: Data(), raw: body, window: window)
        return try CoreLink.decode(data, from: command)
    }

    /// A command that takes an editor's text and only says that it is done.
    public func callRaw(
        _ command: String, _ arguments: CoreArguments, text: String, window: String = CoreClient.mainWindow
    ) async throws {
        let body = try RawBody.data(arguments, text: text)
        _ = try await link.send(command, arguments: Data(), raw: body, window: window)
    }

    /// A command that takes bytes beside its arguments, a picture for example, and only says that it is done.
    public func call(
        _ command: String, _ arguments: CoreArguments, bytes: Data, window: String = CoreClient.mainWindow
    ) async throws {
        _ = try await link.send(command, arguments: CoreJSON.encode(arguments), raw: bytes, window: window)
    }

    /// Starts a command that sends messages through its argument `channel`. They end with its reply; with `staysOpen`
    /// (a terminal, which answers when it has started) only when the reader stops or the client closes.
    public func stream<Reply: Decodable & Sendable>(
        _ command: String, _ arguments: CoreArguments, channel: String, staysOpen: Bool = false,
        window: String = CoreClient.mainWindow
    ) -> CoreStream<Reply> {
        let (channelId, messages) = link.inbox.openChannel()
        let allArguments = arguments.adding("__CHANNEL__:\(channelId)", as: channel)
        // Not `self`: the client may go away meanwhile.
        let reply = Task { [link] () async throws -> Reply in
            do {
                let reply: Reply = try await link.reply(command, allArguments, window: window)
                if !staysOpen {
                    link.inbox.closeChannel(channelId)
                }
                return reply
            } catch {
                link.inbox.closeChannel(channelId)
                throw error
            }
        }
        return CoreStream(messages: messages, reply: reply)
    }

    // MARK: Events and windows

    /// The events for a window, or for all of them, from now on. They end when the window or the client closes.
    public func events(for windowLabel: String) -> AsyncStream<CoreEvent> {
        link.inbox.events(for: windowLabel)
    }

    /// A window closed: its watchers, terminals, searches and events end.
    public func releaseWindow(_ windowLabel: String) {
        link.transport.releaseWindow(windowLabel)
        link.inbox.closeWindow(windowLabel)
    }

    /// Ends the core and returns the program's exit code. May take a few seconds, in which commands may still answer;
    /// the calls open after that fail with `CoreError.closed`, and so does every later one.
    public func shutdown() -> Int32 {
        let exitCode = link.transport.shutdown()
        link.inbox.close()
        return exitCode
    }

    /// The reply as it came, for tests that compare it with the Swift type.
    func replyData(_ command: String, _ arguments: CoreArguments) async throws -> Data {
        try await link.data(command, arguments, window: CoreClient.mainWindow)
    }
}

/// What a call needs of the client, so a stream's task does not hold on to the client itself.
private struct CoreLink: Sendable {
    let transport: any CoreTransport
    let inbox: CoreInbox

    static func decode<Reply: Decodable>(_ data: Data, from command: String) throws -> Reply {
        do {
            return try CoreJSON.decode(Reply.self, from: data)
        } catch {
            throw CoreError.badReply(to: command, error)
        }
    }

    func reply<Reply: Decodable & Sendable>(
        _ command: String, _ arguments: CoreArguments, window: String
    ) async throws -> Reply {
        try Self.decode(await data(command, arguments, window: window), from: command)
    }

    func data(_ command: String, _ arguments: CoreArguments, window: String) async throws -> Data {
        try await send(command, arguments: CoreJSON.encode(arguments), raw: Data(), window: window)
    }

    func send(_ command: String, arguments: Data, raw: Data, window: String) async throws -> Data {
        try Task.checkCancellation()
        let callId = inbox.newCallId()
        let call = CoreCall(callId: callId, windowLabel: window, command: command, arguments: arguments, raw: raw)
        return try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { (reply: CoreInbox.Reply) in
                guard inbox.expectReply(to: callId, reply) else {
                    return
                }
                // Cancelled before the reply was expected: the handler below found nothing to end.
                if Task.isCancelled {
                    inbox.finish(callId, with: .failure(CancellationError()))
                    return
                }
                transport.call(call)
            }
        } onCancel: {
            inbox.finish(callId, with: .failure(CancellationError()))
        }
    }
}
