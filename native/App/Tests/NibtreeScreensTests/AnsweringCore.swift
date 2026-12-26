import Foundation
import NibtreeKit

/// A core that answers every call at once and remembers its name, for the order of what windows tell it.
final class AnsweringCore: CoreTransport, @unchecked Sendable {
    /// JSON by command; the others get null, and no text is kept unsaved.
    private let answers: [String: String]
    private let lock = NSLock()
    private var receiver: (any CoreReceiver)?
    private var names: [String] = []

    init(_ answers: [String: String]) {
        self.answers = ["unsaved_list": "[]"].merging(answers) { $1 }
    }

    /// Each call as "command window".
    var calls: [String] {
        lock.withLock { names }
    }

    func start(_ receiver: any CoreReceiver) -> Bool {
        lock.withLock { self.receiver = receiver }
        return true
    }

    func call(_ call: CoreCall) {
        let receiver = lock.withLock {
            names.append("\(call.command) \(call.windowLabel)")
            return self.receiver
        }
        let json = Data((answers[call.command] ?? "null").utf8)
        receiver?.receiveReply(callId: call.callId, succeeded: true, json: json)
    }

    func releaseWindow(_ windowLabel: String) {
        lock.withLock { names.append("release \(windowLabel)") }
    }

    func shutdown() -> Int32 { 0 }
}
