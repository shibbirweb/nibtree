import Foundation

@testable import NibtreeKit

/// A window whose tools an agent calls, on a core and a disk that the test plays: "/w" with a.ts and b.ts.
@MainActor
final class ToolsPlayer {
    let window: TextsPlayer
    let files: FilesStore
    let tools: McpWindow
    let bridge: McpBridge
    /// What was answered, by the number of the call.
    private(set) var answers: [Int: [McpUiResult]] = [:]
    private var lastId = 0

    var player: StorePlayer { window.player }
    var tabs: TabsStore { window.tabs }

    init(_ folders: [String] = ["/w"], extra: [McpTool] = []) async throws {
        window = try await TextsPlayer(folders)
        files = FilesStore(workspace: window.player.store, refreshDelay: .milliseconds(20))
        files.host.dialogs = window.window.dialogs
        window.tabs.serve(files)
        tools = McpWindow(files: files, texts: window.texts, dialogs: window.window.dialogs)
        tools.menuInputs = { [tabs = window.tabs] in
            var inputs = MenuInputs()
            inputs.read(tabs)
            return inputs
        }
        bridge = McpBridge(window: tools, tools: McpTools.all + extra)
        window.player.holdsAlso.insert("mcp_ui_respond")
    }

    func stop() {
        bridge.close()
        window.stop()
    }

    /// The core sends a call; gives its number.
    @discardableResult
    func send(_ tool: String, _ arguments: [String: JSONValue] = [:], isForAll: Bool = false) throws -> Int {
        lastId += 1
        let request = McpUiRequest(requestId: lastId, tool: tool, arguments: .object(arguments))
        var event = CoreEvent(name: McpUiRequest.name, json: Data(try Samples.json(request).utf8))
        event.isForAll = isForAll
        bridge.hear(event)
        return lastId
    }

    /// Reads what the bridge sent to the core.
    private func collect() throws {
        let sent = player.held.filter { $0.command == "mcp_ui_respond" }
        player.held.removeAll { $0.command == "mcp_ui_respond" }
        for call in sent {
            let arguments = try CoreJSON.decode(JSONValue.self, from: call.arguments)
            let result = try CoreJSON.decode(
                McpUiResult.self, from: Data(try Samples.json(arguments["result"] ?? .null).utf8))
            answers[Int(arguments["requestId"]?.number ?? 0), default: []].append(result)
            player.core.answer(call, "null")
        }
    }

    func answer(to requestId: Int) async throws -> McpUiResult {
        for _ in 0..<1500 {
            try collect()
            if let answer = answers[requestId]?.first {
                return answer
            }
            try await Task.sleep(for: .milliseconds(20))
        }
        throw SceneProblem("No answer to call \(requestId)")
    }

    func call(_ tool: String, _ arguments: [String: JSONValue] = [:]) async throws -> McpUiResult {
        try await answer(to: send(tool, arguments))
    }

    /// The text of a call that has to be refused.
    func refusal(_ tool: String, _ arguments: [String: JSONValue] = [:]) async throws -> String {
        let answer = try await call(tool, arguments)
        return answer.ok ? "it was done: \(answer.text)" : answer.text
    }

    /// Waits a moment and counts the answers to a call.
    func answerCount(_ requestId: Int) async throws -> Int {
        try await Task.sleep(for: .milliseconds(200))
        try collect()
        return answers[requestId]?.count ?? 0
    }
}
