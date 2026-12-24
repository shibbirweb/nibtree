import Foundation

@testable import NibtreeKit

/// Compares the replies of a command with the Swift type they are read into: each is decoded, encoded again, and must
/// give the same JSON. So a field Swift does not know fails the test, with its path. Give it every reply a test gets
/// for one command, then expect `problems` to be empty.
///
/// Swift leaves out a nil, so a field that is null looks like one Swift lacks. It counts as known once any reply has a
/// value there. One that is null in all of them is a problem too, unless `leftOut` names it with the reason.
struct ReplyCheck {
    let command: String
    /// Path to reason: fields Swift does not have on purpose, and those that no reply here fills.
    var leftOut: [String: String] = [:]

    private var known: Set<String> = []
    private var onlyNull: Set<String> = []
    private var differences: Set<String> = []

    init(_ command: String, leftOut: [String: String] = [:]) {
        self.command = command
        self.leftOut = leftOut
    }

    /// Runs the command and adds its reply.
    @discardableResult
    mutating func run<Reply: Codable & Sendable>(
        _ client: CoreClient, _ arguments: CoreArguments, as type: Reply.Type
    ) async throws -> Reply {
        let json = try await client.replyData(command, arguments)
        return try add(json, as: type)
    }

    /// Adds a reply, or an event's payload.
    @discardableResult
    mutating func add<Reply: Codable>(_ json: Data, as type: Reply.Type) throws -> Reply {
        let reply = try CoreJSON.decode(type, from: json)
        let sent = try CoreJSON.decode(JSONValue.self, from: json)
        let kept = try CoreJSON.decode(JSONValue.self, from: CoreJSON.encode(reply))
        compare(sent, kept, at: "")
        return reply
    }

    var problems: [String] {
        let nulls = onlyNull.subtracting(known).map { "\($0): null in every reply, or Swift lacks it" }
        return (Array(differences) + nulls)
            .filter { problem in !leftOut.keys.contains { problem.hasPrefix("\($0):") } }
            .sorted()
    }

    private mutating func compare(_ sent: JSONValue, _ kept: JSONValue, at path: String) {
        switch (sent, kept) {
        case (.object(let sentObject), .object(let keptObject)):
            for (key, value) in sentObject {
                let keyPath = path.isEmpty ? key : "\(path).\(key)"
                if let keptValue = keptObject[key] {
                    known.insert(keyPath)
                    compare(value, keptValue, at: keyPath)
                } else if value == .null {
                    onlyNull.insert(keyPath)
                } else {
                    differences.insert("\(keyPath): Swift lacks it")
                }
            }
            for key in keptObject.keys where sentObject[key] == nil {
                differences.insert("\(path.isEmpty ? key : "\(path).\(key)"): the core does not send it")
            }
        case (.array(let sentItems), .array(let keptItems)) where sentItems.count == keptItems.count:
            for (sentItem, keptItem) in zip(sentItems, keptItems) {
                compare(sentItem, keptItem, at: "\(path)[]")
            }
        default:
            if sent != kept {
                differences.insert("\(path): \(sent) became \(kept)")
            }
        }
    }
}
