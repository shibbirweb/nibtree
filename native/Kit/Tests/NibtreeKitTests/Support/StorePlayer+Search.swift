@testable import NibtreeKit

/// What the test's core says of the index of files, and what it was asked.
struct SearchPlay {
    var progress = FileSearchProgress(indexed: 6, done: true, truncated: false)
    var asked: [String] = []
    var windows: Set<String> = []
    /// "open" and "close" in their order.
    var calls: [String] = []
    /// Where the messages of the last popup go.
    var channelId: UInt32?
    var failure: String?
    var symbols = SymbolPlay()
    var texts = TextPlay()
}

extension StorePlayer {
    func answerSearch(_ call: CoreCall) {
        search.windows.insert(call.windowLabel)
        if let failure = search.failure {
            core.fail(call, #"{"kind":"io","message":"\#(failure)"}"#)
            return
        }
        switch call.command {
        case "file_search_open":
            search.calls.append("open")
            search.channelId = argument("progress", of: call).split(separator: ":").last.flatMap { UInt32($0) }
            answer(call, search.progress)
        case "file_search_query":
            let query = argument("query", of: call)
            search.asked.append(query)
            let arguments = try? CoreJSON.decode(JSONValue.self, from: call.arguments)
            answer(call, found(for: query, in: arguments?["workspaceRoots"]?.texts ?? []))
        default:
            search.calls.append("close")
            core.answer(call, "null")
        }
    }

    /// Every file of these folders whose name has the text.
    private func found(for query: String, in roots: [String]) -> FileSearchResults {
        let text = TypedPlace(query).text
        let items = entries.filter { roots.contains($0.key) }.flatMap { root, entries in
            entries.filter { $0.name.contains(text) }.map { entry in
                FileSearchItem(
                    path: "\(root)/\(entry.name)", root: root, relativePath: entry.name, indices: [0], score: 1)
            }
        }
        return FileSearchResults(
            items: items, matched: items.count, indexed: search.progress.indexed, done: search.progress.done,
            truncated: search.progress.truncated, line: nil, column: nil)
    }

    /// The index tells how far it is.
    func tell(_ progress: FileSearchProgress) throws {
        search.progress = progress
        if let channelId = search.channelId {
            core.send(.json(try CoreJSON.encode(progress)), channelId: channelId)
        }
    }
}
