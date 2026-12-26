import Foundation
import Testing

@testable import NibtreeKit

#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

/// The MCP server of the real core, on a free port and never the current app's. In the same suite as the tests of the
/// settings, so that they run one after the other: they share the settings folder.
extension RealCoreTests {
    private static let listTools = #"{"jsonrpc":"2.0","id":1,"method":"tools/list"}"#

    /// Posts a message as a tool does: the HTTP status, and the answer.
    private func post(
        _ body: String, to status: McpStatus, headers: [String: String]
    ) async throws -> (code: Int, answer: String) {
        var request = URLRequest(url: try #require(URL(string: status.url)))
        request.httpMethod = "POST"
        request.httpBody = Data(body.utf8)
        request.timeoutInterval = 30
        for (name, value) in headers.merging(["Content-Type": "application/json"], uniquingKeysWith: { $1 }) {
            request.setValue(value, forHTTPHeaderField: name)
        }
        let session = URLSession(configuration: .ephemeral)
        defer { session.invalidateAndCancel() }
        let (data, response) = try await session.data(for: request)
        return ((response as? HTTPURLResponse)?.statusCode ?? 0, String(decoding: data, as: UTF8.self))
    }

    private func canListen(on port: Int) async throws -> Bool {
        let client = try RealCore.client()
        let status = try await client.mcpConfigure(enabled: true, cliEnabled: false, port: port, toolStates: [:])
        return status.running && status.error == nil
    }

    private func turnOff(_ client: CoreClient) async throws {
        let status = try await client.mcpConfigure(enabled: false, cliEnabled: false, port: 48731, toolStates: [:])
        #expect(!status.running && status.token == nil && status.error == nil)
    }

    @Test("the server answers with the token, refuses without it and web pages, and lets go of its port")
    func mcpServer() async throws {
        let client = try RealCore.client()
        try RealCore.removeSettings()
        let port = try HeldPort.free()
        let status = try await client.mcpConfigure(enabled: true, cliEnabled: false, port: port, toolStates: [:])
        #expect(status.running && status.error == nil && status.port == port)
        #expect(try await client.mcpStatus() == status)
        let key = ["Authorization": "Bearer \(try #require(status.token))"]
        let listed = try await post(Self.listTools, to: status, headers: key)
        #expect(listed.code == 200)
        #expect(listed.answer.contains("git_status") && !listed.answer.contains(#""name":"clone_repository""#))
        #expect(try await post(Self.listTools, to: status, headers: [:]).code == 401)
        let ofPage = key.merging(["Origin": "http://localhost:3000"]) { $1 }
        #expect(try await post(Self.listTools, to: status, headers: ofPage).code == 403)

        let renewed = try await client.mcpRegenerateToken()
        #expect(renewed.token != status.token)
        #expect(try await post(Self.listTools, to: status, headers: key).code == 401)
        try await turnOff(client)
        await #expect(throws: (any Error).self) { try await post(Self.listTools, to: status, headers: key) }
        #expect(try await canListen(on: port), "the port was not let go")
        try await turnOff(client)
    }

    @Test("a port that something else has is told, and works once it is free")
    func takenPort() async throws {
        let client = try RealCore.client()
        let held = try HeldPort()
        let taken = try await client.mcpConfigure(enabled: true, cliEnabled: true, port: held.port, toolStates: [:])
        #expect(!taken.running)
        #expect(taken.error == "Port \(held.port) is already in use. Choose another port in Settings.")
        let file = RealCore.settingsFolder.appendingPathComponent("mcp.json")
        #expect(try String(contentsOf: file, encoding: .utf8).contains("already in use"))
        held.letGo()
        #expect(try await canListen(on: held.port))
        #expect(try !String(contentsOf: file, encoding: .utf8).contains("already in use"))
        try await turnOff(client)
    }

    @Test("the types of the server's replies have every field")
    func mcpReplies() async throws {
        let client = try RealCore.client()
        let tool = McpUiTool(
            name: "show_test", title: "Show", description: "A test.", category: "App", readOnly: true,
            inputSchema: .object(["type": .string("object")]))
        try await client.mcpRegisterUiTools([tool])
        let port = try HeldPort.free()
        let arguments: CoreArguments = [
            "enabled": true, "cliEnabled": true, "port": port, "toolStates": ["git_push": true],
        ]
        var check = ReplyCheck("mcp_configure", leftOut: ["error": "no error", "cliInstalledPath": "not installed"])
        let status = try await check.run(client, arguments, as: McpStatus.self)
        #expect(check.problems == [])
        #expect(status.cliEnabled && status.cliFolder.hasSuffix("/.local/bin"))
        var tools = ReplyCheck("mcp_tools")
        let found = try await tools.run(client, [:], as: [McpToolInfo].self)
        #expect(tools.problems == [])
        #expect(found.first { $0.name == "show_test" }?.kind == .ui)
        #expect(found.first { $0.name == "git_push" }.map { $0.enabled && !$0.defaultEnabled } == true)
        #expect(found.allSatisfy { [.ui, .backend].contains($0.kind) })
        #expect(found.allSatisfy { McpToolStates.categories.contains($0.category) })

        let events = client.events(for: "mcp test")
        let key = ["Authorization": "Bearer \(try #require(status.token))"]
        for name in ["list_workspace", "git_status"] {
            let call = #"{"jsonrpc":"2.0","id":1,"method":"tools/call","params":{"name":"\#(name)","arguments":{}}}"#
            #expect(try await post(call, to: status, headers: key).code == 200)
        }
        client.releaseWindow("mcp test")
        var activity = ReplyCheck("mcp_activity")
        let calls = try await activity.run(client, [:], as: [McpActivity].self)
        #expect(activity.problems == [])
        #expect(calls.map(\.tool) == ["list_workspace", "git_status"])
        // Without a repository the second one fails.
        #expect(calls.map(\.ok) == [true, false])
        #expect(calls.allSatisfy { $0.client == .mcp })
        let heard = await collect(events).filter { $0.name == McpActivity.eventName }
        #expect(try heard.map { try $0.payload(as: McpActivity.self) } == calls)
        // Nobody asked for these.
        try await client.mcpUiRespond(requestId: 99, result: McpUiResult(ok: true, text: "late"))
        try await client.mcpAnswerPicture(requestId: 99, png: Data([1]))
        try await client.mcpRefusePicture(requestId: 99, message: "late")
        try await client.mcpRegisterUiTools([])
        try await turnOff(client)
    }

    @MainActor
    @Test("settings that could not be read never switch a running server off")
    func unreadableSettings() async throws {
        let client = try RealCore.client()
        try RealCore.removeSettings()
        let port = try HeldPort.free()
        let patch = ConfigPatch(
            set: [
                ConfigPatchSet(path: ["mcpEnabled"], value: .bool(true)),
                ConfigPatchSet(path: ["mcpPort"], value: .number(Double(port))),
            ], remove: [])
        try await client.updateConfig(configName: .settings, patch: patch, window: "test")
        let server = McpServer(client: client)
        let first = SettingsStore(client: client, windowLabel: "mcp first")
        // Not read yet: these are the defaults.
        server.use(first)
        await server.finish()
        #expect(server.status == nil)
        await first.load()
        server.use(first)
        await server.finish()
        #expect(server.status?.running == true)

        let path = RealCore.settingsFolder.appendingPathComponent("settings.json").path
        try RealCore.write("{ no JSON", to: path)
        let second = SettingsStore(client: client, windowLabel: "mcp second")
        await second.load()
        server.use(second)
        await server.finish()
        #expect(try await client.mcpStatus().running)
        for (store, label) in [(first, "mcp first"), (second, "mcp second")] {
            await store.close()
            client.releaseWindow(label)
        }
        try RealCore.removeSettings()
        try await turnOff(client)
    }
}
