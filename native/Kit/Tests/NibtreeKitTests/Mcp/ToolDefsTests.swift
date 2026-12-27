import Foundation
import Testing

@testable import NibtreeKit

/// The tools beside the current app's, by a file that `src/lib/mcp/nativeCases.test.ts` keeps equal to `toolDefs.ts`.
@Suite("MCP tools as in the current app")
struct ToolDefsTests {
    /// The part of the plan that brings a tool which this app does not have yet.
    static let later: [String: Int] = [
        "open_settings": 52, "set_markdown_mode": 54, "show_commit": 36, "show_changes_diff": 31, "list_scripts": 51,
        "run_script": 51, "stop_run": 51, "list_terminals": 49, "new_terminal": 49, "send_terminal_text": 49,
        "get_ui_performance": 65, "scroll_view": 65,
    ]
    /// They look into a web page.
    static let leftOut: Set<String> = ["inspect_elements", "inspect_layout", "trace_scrolls"]
    /// Tools with other words here, as long as some panels and the terminals are not there.
    static let changed: Set<String> = ["get_app_state", "show_panel"]

    private static func cases() throws -> [String: [String]] {
        let tests = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
        let data = try Data(contentsOf: tests.appendingPathComponent("Fixtures/mcp-tool-cases.json"))
        guard case .object(let fields) = try CoreJSON.decode(JSONValue.self, from: data) else {
            return [:]
        }
        return fields.filter { $0.key != "about" }.mapValues(\.texts)
    }

    /// A tool as the file has it: its head, its words, and each argument.
    private func lines(_ tool: McpUiTool) -> [String] {
        let effect = tool.destructive ? "destructive" : tool.readOnly ? "read only" : "writes"
        let needed = Set(tool.inputSchema["required"]?.texts ?? [])
        guard case .object(let properties)? = tool.inputSchema["properties"] else {
            return []
        }
        let arguments = properties.sorted { $0.key < $1.key }.flatMap { name, schema -> [String] in
            guard case .object(let fields) = schema else {
                return []
            }
            let rest = fields.filter { !["description", "enum"].contains($0.key) }.sorted { $0.key < $1.key }
                .map { "\($0.key)=\(value($0.value))" }
            let head = "> \(name)\(needed.contains(name) ? " (needed)" : ""): \(rest.joined(separator: ", "))"
            let words = fields["enum"].map { cut("one of \($0.texts.joined(separator: ", "))") } ?? []
            return [head] + words + cut(fields["description"]?.text ?? "")
        }
        return ["\(tool.title) | \(tool.category) | \(effect)"] + cut(tool.description) + arguments
    }

    private func value(_ json: JSONValue) -> String {
        switch json {
        case .string(let text): text
        case .bool(let flag): "\(flag)"
        case .number(let number): "\(Int(number))"
        case .object(let fields):
            fields.sorted { $0.key < $1.key }.map { "\($0.key) \(value($0.value))" }.joined(separator: " ")
        case .array, .null: "?"
        }
    }

    /// A long text in lines of at most 100 characters.
    private func cut(_ text: String) -> [String] {
        var lines: [String] = []
        var line = ""
        for word in text.split(separator: " ") {
            if !line.isEmpty, line.count + 1 + word.count > 100 {
                lines.append(line)
                line = ""
            }
            line += (line.isEmpty ? "" : " ") + word
        }
        return line.isEmpty ? lines : lines + [line]
    }

    @Test("names, titles, words, flags and arguments")
    func definitions() throws {
        let cases = try Self.cases()
        #expect(cases.count == 30)
        let tools = Dictionary(uniqueKeysWithValues: McpTools.all.map { ($0.name, $0.definition) })
        #expect(tools.count == 17)
        for (name, wanted) in cases.sorted(by: { $0.key < $1.key }) {
            guard let tool = tools[name] else {
                #expect(Self.later[name] != nil || Self.leftOut.contains(name), "\(name) is nowhere")
                continue
            }
            let found = lines(tool)
            if Self.changed.contains(name) {
                #expect(found != wanted && found.first == wanted.first, "\(name)")
            } else {
                #expect(found == wanted, "\(name)")
            }
        }
        let unknown = Set(tools.keys).union(Self.later.keys).union(Self.leftOut).subtracting(cases.keys)
        #expect(unknown.isEmpty)
    }

    @Test("other words are plain sentences too, and only shown panels are offered")
    func words() {
        for tool in McpTools.all.map(\.definition) {
            #expect(tool.description.hasSuffix(".") && !tool.title.isEmpty, "\(tool.name)")
            #expect(McpToolStates.categories.contains(tool.category), "\(tool.name)")
            #expect(tool.inputSchema["additionalProperties"] == .bool(false), "\(tool.name)")
            #expect(tool.startsOn == !tool.destructive)
        }
        #expect(McpTools.panels.map(\.word) == ["changes", "files"])
    }
}
