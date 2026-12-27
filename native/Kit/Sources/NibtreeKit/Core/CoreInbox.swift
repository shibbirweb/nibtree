import Foundation

/// Where the core's answers, events and stream messages arrive, and who waits for them. It outlives the client: the
/// core keeps it until the process ends. Everything goes into its stream inside the callback, so the order stays.
final class CoreInbox: CoreReceiver {
    typealias Reply = CheckedContinuation<Data, any Error>

    private struct Listener: Sendable {
        let windowLabel: String
        let events: AsyncStream<CoreEvent>.Continuation
    }

    private struct State: Sendable {
        var isClosed = false
        var lastId: UInt64 = 0
        var lastChannelId: UInt32 = 0
        var replies: [UInt64: Reply] = [:]
        var channels: [UInt32: AsyncStream<CoreMessage>.Continuation] = [:]
        var listeners: [UInt64: Listener] = [:]

        mutating func nextId() -> UInt64 {
            lastId += 1
            return lastId
        }
    }

    private let state = LockedBox(State())

    // MARK: Calls

    func newCallId() -> UInt64 {
        state.withValue { $0.nextId() }
    }

    /// Keeps who waits for a call. After closing it answers with an error at once and returns false.
    func expectReply(to callId: UInt64, _ reply: Reply) -> Bool {
        let isOpen = state.withValue { state in
            if !state.isClosed {
                state.replies[callId] = reply
            }
            return !state.isClosed
        }
        if !isOpen {
            reply.resume(throwing: CoreError.closed)
        }
        return isOpen
    }

    /// Ends the wait for a call. Whoever takes the continuation out resumes it, so it is resumed only once.
    func finish(_ callId: UInt64, with result: Result<Data, any Error>) {
        let reply = state.withValue { $0.replies.removeValue(forKey: callId) }
        reply?.resume(with: result)
    }

    func receiveReply(callId: UInt64, succeeded: Bool, json: Data) {
        if succeeded {
            finish(callId, with: .success(json))
            return
        }
        do {
            finish(callId, with: .failure(try CoreJSON.decode(CoreError.self, from: json)))
        } catch {
            finish(callId, with: .failure(CoreError.badReply(to: "a failed command", error)))
        }
    }

    // MARK: Events

    func events(for windowLabel: String) -> AsyncStream<CoreEvent> {
        let (stream, events) = AsyncStream.makeStream(of: CoreEvent.self)
        let (listenerId, isOpen) = state.withValue { state in
            let listenerId = state.nextId()
            if !state.isClosed {
                state.listeners[listenerId] = Listener(windowLabel: windowLabel, events: events)
            }
            return (listenerId, !state.isClosed)
        }
        if isOpen {
            events.onTermination = { [weak self] _ in
                self?.removeListener(listenerId)
            }
        } else {
            events.finish()
        }
        return stream
    }

    func receiveEvent(_ event: CoreEvent, for target: CoreTarget) {
        let listeners = state.withValue { state in
            state.listeners.values.filter { target.includes($0.windowLabel) }
        }
        var event = event
        event.isForAll = target == .all
        for listener in listeners {
            listener.events.yield(event)
        }
    }

    /// A window closed: its events end.
    func closeWindow(_ windowLabel: String) {
        let closed = state.withValue { state in
            let closed = state.listeners.filter { $0.value.windowLabel == windowLabel }
            for listenerId in closed.keys {
                state.listeners[listenerId] = nil
            }
            return closed
        }
        for listener in closed.values {
            listener.events.finish()
        }
    }

    private func removeListener(_ listenerId: UInt64) {
        // Let go outside the lock.
        _ = state.withValue { $0.listeners.removeValue(forKey: listenerId) }
    }

    // MARK: Streams

    func openChannel() -> (channelId: UInt32, messages: AsyncStream<CoreMessage>) {
        let (stream, messages) = AsyncStream.makeStream(of: CoreMessage.self)
        let (channelId, isOpen) = state.withValue { state in
            state.lastChannelId += 1
            if !state.isClosed {
                state.channels[state.lastChannelId] = messages
            }
            return (state.lastChannelId, !state.isClosed)
        }
        if isOpen {
            messages.onTermination = { [weak self] _ in
                self?.closeChannel(channelId)
            }
        } else {
            messages.finish()
        }
        return (channelId, stream)
    }

    func receiveMessage(_ message: CoreMessage, channelId: UInt32) {
        let messages = state.withValue { $0.channels[channelId] }
        messages?.yield(message)
    }

    func closeChannel(_ channelId: UInt32) {
        let messages = state.withValue { $0.channels.removeValue(forKey: channelId) }
        messages?.finish()
    }

    // MARK: The end

    /// Fails every open call and ends every stream. What the core still sends is dropped.
    func close() {
        let left = state.withValue { state in
            let left = state
            state.isClosed = true
            state.replies = [:]
            state.channels = [:]
            state.listeners = [:]
            return left
        }
        for reply in left.replies.values {
            reply.resume(throwing: CoreError.closed)
        }
        for messages in left.channels.values {
            messages.finish()
        }
        for listener in left.listeners.values {
            listener.events.finish()
        }
    }
}
