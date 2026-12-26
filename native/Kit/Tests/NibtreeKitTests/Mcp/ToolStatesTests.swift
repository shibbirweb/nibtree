import Testing

@testable import NibtreeKit

/// The cases of `src/lib/mcp/toolStates.test.ts`.
@Suite("Tool switches")
struct ToolStatesTests {
    private static func tool(
        _ name: String, _ title: String, _ description: String, _ category: String, readOnly: Bool = false,
        destructive: Bool = false, startsOn: Bool? = nil
    ) -> McpToolInfo {
        let isOn = startsOn ?? !destructive
        return McpToolInfo(
            name: name, title: title, description: description, category: category, kind: .backend,
            readOnly: readOnly, destructive: destructive, defaultEnabled: isOn, enabled: isOn,
            inputSchema: .object([:]))
    }

    private let status = tool("git_status", "Git Status", "Shows the status.", "Git", readOnly: true)
    private let send = tool("send_terminal_text", "Send Text", "Types into a terminal.", "Terminal", destructive: true)
    private let open = tool("open_file", "Open File", "Opens a file.", "Files", readOnly: true)
    private let trash = tool("trash_paths", "Move to Trash", "Moves files to the Trash.", "Files", destructive: true)
    private let create = tool("create_file", "Create File", "Creates a file.", "Files")
    private let commit = tool("git_commit", "Commit", "Commits.", "Git")
    private let clone = tool("clone_repository", "Clone", "Clones.", "Git", startsOn: false)

    @Test("are on unless the tool is destructive")
    func usual() {
        #expect(McpToolStates.isOn(status, [:]))
        #expect(!McpToolStates.isOn(send, [:]))
        #expect(!McpToolStates.isOn(status, ["git_status": false]))
        #expect(McpToolStates.isOn(send, ["send_terminal_text": true]))
        #expect(McpToolStates.switched([:], [trash, create], on: true) == ["trash_paths": true])
        let schema = JSONValue.object([:])
        let ofWindow = McpUiTool(name: "a", title: "A", description: "", category: "App", inputSchema: schema)
        #expect(McpToolStates.isOn(ofWindow, [:]))
    }

    @Test("follow the core for a tool that starts off without being destructive")
    func startsOff() {
        #expect(!McpToolStates.isOn(clone, [:]))
        #expect(McpToolStates.isOn(clone, ["clone_repository": true]))
        #expect(McpToolStates.switched([:], [clone], on: true) == ["clone_repository": true])
        #expect(McpToolStates.switched(["clone_repository": true], [clone], on: false) == [:])
        #expect(McpToolStates.changed(["clone_repository": true], [clone, status]) == [clone])
    }

    @Test("keep only what is not as it starts")
    func keepsChanges() {
        let off = McpToolStates.switched([:], [status], on: false)
        #expect(off == ["git_status": false])
        #expect(McpToolStates.switched(off, [status], on: true) == [:])
        #expect(McpToolStates.switched(["send_terminal_text": true], [send], on: false) == [:])
        let both = McpToolStates.switched(["other": false], [status, send], on: false)
        #expect(both == ["other": false, "git_status": false])
    }

    @Test("go back to how these tools start, and leave the others")
    func restores() {
        let states = ["git_status": false, "send_terminal_text": true, "trash_paths": true, "git_commit": false]
        #expect(McpToolStates.changed(states, [status, send, open, trash]) == [status, send, trash])
        #expect(McpToolStates.changed(["git_status": true, "send_terminal_text": false], [status, send]) == [])
        let some = McpToolStates.restored(states, [status, send, open])
        #expect(some == ["trash_paths": true, "git_commit": false])
        #expect(McpToolStates.restored(states, [status, send, trash, commit]) == [:])
    }

    @Test("filters on every word")
    func filters() {
        let tools = [status, send, open, commit]
        #expect(McpToolStates.filtered(tools, by: " ") == tools)
        #expect(McpToolStates.filtered(tools, by: "git") == [status, commit])
        #expect(McpToolStates.filtered(tools, by: "Terminal types") == [send])
        #expect(McpToolStates.filtered(tools, by: "nothing") == [])
    }

    @Test("groups by category in a fixed order, by title in each")
    func groups() {
        let later = Self.tool("x", "X", "", "Later")
        let groups = McpToolStates.groups([send, later, status, open, commit])
        #expect(groups.map(\.category) == ["Git", "Files", "Terminal", "Later"])
        #expect(groups.first?.tools == [commit, status])
    }

    @Test("labels the tools")
    func labels() {
        let badges = [status, commit, send, trash, create].map { McpToolStates.badge(of: $0) }
        #expect(badges == ["read only", "can change files", "destructive", "destructive", "can change files"])
        #expect(McpToolStates.countLabel(on: 31, of: 58) == "31 of 58 tools on")
        #expect(McpToolStates.countLabel(on: 1, of: 1) == "1 of 1 tool on")
    }
}
