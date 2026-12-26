import Foundation

@testable import NibtreeKit

/// A core the test plays itself: it hands over the calls and sends whatever the test says.
final class FakeCore: CoreTransport {
    private struct State: Sendable {
        var receiver: (any CoreReceiver)?
        var released: [String] = []
    }

    private let state = LockedBox(State())
    private let calls: AsyncStream<CoreCall>
    private let newCalls: AsyncStream<CoreCall>.Continuation

    init() {
        (calls, newCalls) = AsyncStream.makeStream(of: CoreCall.self)
    }

    /// A started client over a fake core.
    static func client() throws -> (CoreClient, FakeCore) {
        let core = FakeCore()
        let client = CoreClient(transport: core)
        try client.start()
        return (client, core)
    }

    var released: [String] {
        state.withValue { $0.released }
    }

    private var receiver: (any CoreReceiver)? {
        state.withValue { $0.receiver }
    }

    // MARK: What the client asks

    func start(_ receiver: any CoreReceiver) -> Bool {
        state.withValue { state in
            guard state.receiver == nil else {
                return false
            }
            state.receiver = receiver
            return true
        }
    }

    func call(_ call: CoreCall) {
        newCalls.yield(call)
    }

    func releaseWindow(_ windowLabel: String) {
        state.withValue { $0.released.append(windowLabel) }
    }

    func shutdown() -> Int32 {
        7
    }

    // MARK: What the test does

    /// The next call, waiting for it.
    func nextCall() async -> CoreCall? {
        var iterator = calls.makeAsyncIterator()
        return await iterator.next()
    }

    func answer(_ call: CoreCall, _ json: String) {
        receiver?.receiveReply(callId: call.callId, succeeded: true, json: Data(json.utf8))
    }

    func fail(_ call: CoreCall, _ json: String) {
        receiver?.receiveReply(callId: call.callId, succeeded: false, json: Data(json.utf8))
    }

    func send(_ name: String, to target: CoreTarget) {
        send(CoreEvent(name: name, json: Data("null".utf8)), to: target)
    }

    func send(_ event: CoreEvent, to target: CoreTarget) {
        receiver?.receiveEvent(event, for: target)
    }

    func send(_ message: CoreMessage, channelId: UInt32) {
        receiver?.receiveMessage(message, channelId: channelId)
    }
}

/// Everything a stream still has, until it ends.
func collect<Element: Sendable>(_ stream: AsyncStream<Element>) async -> [Element] {
    var elements: [Element] = []
    for await element in stream {
        elements.append(element)
    }
    return elements
}
