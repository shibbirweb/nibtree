import Foundation
import Testing

@testable import NibtreeKit

/// When the app's one server is told of the settings, over a core the test plays.
@MainActor
@Suite("MCP server of the app", .timeLimit(.minutes(1)))
struct McpServerTests {
    private func preferences(port: Int = 5000, isOn: Bool = true) -> Preferences {
        var preferences = Preferences()
        preferences[Preferences.mcpEnabled] = isOn
        preferences[Preferences.mcpPort] = port
        return preferences
    }

    private func answer(_ call: CoreCall, _ core: FakeCore) throws -> JSONValue {
        let arguments = try CoreJSON.decode(JSONValue.self, from: call.arguments)
        let status = McpStatus(
            enabled: true, cliEnabled: false, running: true, port: Int(arguments["port"]?.number ?? 0), url: "",
            token: nil, error: nil, cliCommand: "", cliInstalledPath: nil, cliFolder: "", cliOnPath: false)
        core.answer(call, try Samples.json(status))
        return arguments
    }

    @Test("one call after the other, the newest wins, and the same settings are sent once")
    func newest() async throws {
        let (client, core) = try FakeCore.client()
        let server = McpServer(client: client)
        server.use(preferences(port: 5001))
        let first = try #require(await core.nextCall())
        #expect(first.command == "mcp_configure")
        for port in [5002, 5003, 5004] {
            server.use(preferences(port: port))
        }
        let sent = try answer(first, core)
        #expect(sent["port"] == .number(5001))
        #expect(sent["enabled"] == .bool(true) && sent["cliEnabled"] == .bool(false))
        #expect(sent["toolStates"] == .object([:]))
        let second = try #require(await core.nextCall())
        #expect(try answer(second, core)["port"] == .number(5004))
        await server.finish()
        #expect(server.status?.port == 5004)
        // Another window tells the same, and one tells of a setting that is not the server's.
        server.use(preferences(port: 5004))
        var other = preferences(port: 5004)
        other[Preferences.tabSize] = 8
        server.use(other)
        server.use(preferences(isOn: false))
        let third = try #require(await core.nextCall())
        #expect(try answer(third, core)["enabled"] == .bool(false))
        await server.finish()
    }

    @Test("a call that fails is told, and sent again with the next news")
    func fails() async throws {
        let (client, core) = try FakeCore.client()
        let server = McpServer(client: client)
        server.use(preferences())
        let first = try #require(await core.nextCall())
        core.fail(first, #"{"kind":"invalid","message":"No home folder"}"#)
        await server.finish()
        #expect(server.problem == "No home folder")
        server.use(preferences())
        let second = try #require(await core.nextCall())
        _ = try answer(second, core)
        await server.finish()
        #expect(server.problem == nil && server.status?.running == true)
    }
}
