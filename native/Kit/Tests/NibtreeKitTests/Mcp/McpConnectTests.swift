import Foundation
import Testing

@testable import NibtreeKit

/// The cases of `src/lib/mcp/connect.test.ts` for a Mac, with this app's own names.
@Suite("Connecting tools")
struct McpConnectTests {
    private let url = "http://127.0.0.1:48731/mcp"
    /// A folder with a space, so the path needs quotes.
    private let program = "/Applications/Nibtree Native.app/Contents/MacOS/NibtreeNative"
    private let link = "/Users/me/.local/bin/nibtree-native"

    private func status(_ cliCommand: String, link: String? = nil, onPath: Bool = false) -> McpStatus {
        McpStatus(
            enabled: true, cliEnabled: true, running: true, port: 48731, url: url, token: "abc", error: nil,
            cliCommand: cliCommand, cliInstalledPath: link, cliFolder: "/Users/me/.local/bin", cliOnPath: onPath)
    }

    @Test("the command for Claude Code")
    func claude() {
        let command = "claude mcp add --transport http nibtree-native http://127.0.0.1:48731/mcp "
            + "--header \"Authorization: Bearer abc\""
        #expect(McpConnect.claudeCommand(url: url, token: "abc") == command)
    }

    @Test("the JSON for other tools")
    func json() throws {
        let text = McpConnect.jsonConfig(url: url, token: "abc")
        let server = JSONValue.object([
            "type": .string("http"), "url": .string(url),
            "headers": .object(["Authorization": .string("Bearer abc")]),
        ])
        let expected = JSONValue.object(["mcpServers": .object(["nibtree-native": server])])
        #expect(try CoreJSON.decode(JSONValue.self, from: Data(text.utf8)) == expected)
    }

    @Test("hides the token")
    func masks() {
        #expect(McpConnect.masked("abcdef") == "••••••")
        #expect(McpConnect.masked(String(repeating: "a", count: 64)).count == 24)
    }

    @Test("the short name once it is installed on the path, else a path in quotes when it needs them")
    func prefix() {
        let command = "\(program) cli"
        #expect(McpConnect.cliPrefix(status(command, link: link, onPath: true)) == "nibtree-native cli")
        #expect(McpConnect.cliPrefix(status(command, link: link)) == "\(link) cli")
        #expect(McpConnect.cliPrefix(status(command, onPath: true)) == "'\(program)' cli")
        #expect(McpConnect.cliPrefix(status("")) == "nibtree-native cli")
        #expect(McpConnect.quoted("it's") == #"'it'\''s'"#)
        #expect(McpConnect.quoted("") == "''")
    }

    @Test("the examples begin with it")
    func examples() {
        let commands = McpConnect.cliExamples("nibtree-native cli").map(\.command)
        #expect(commands == [
            "nibtree-native cli status", "nibtree-native cli tools", "nibtree-native cli call get_app_state",
            "nibtree-native cli screenshot ~/Desktop/gm.png",
        ])
    }
}
