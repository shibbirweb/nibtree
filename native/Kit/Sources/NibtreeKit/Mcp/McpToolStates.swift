import Foundation

/// What a switch of a tool needs of it. A tool of the core says itself whether it starts on.
public protocol McpToolSwitch {
    var name: String { get }
    var destructive: Bool { get }
    var startsOn: Bool { get }
}

extension McpToolInfo: McpToolSwitch {
    public var startsOn: Bool { defaultEnabled }
}

extension McpUiTool: McpToolSwitch {
    public var startsOn: Bool { !destructive }
}

/// The switches of the tools (`src/lib/mcp/toolStates.ts`): the settings keep only the tools that are not as they
/// start, by name.
public enum McpToolStates {
    /// The order of the groups.
    public static let categories = [
        "Workspace", "Git", "Files", "Search", "Scripts", "Terminal", "App", "Performance",
    ]

    public static func isOn(_ tool: some McpToolSwitch, _ states: [String: Bool]) -> Bool {
        states[tool.name] ?? tool.startsOn
    }

    /// Switches tools. One that is as it starts again leaves the settings.
    public static func switched(
        _ states: [String: Bool], _ tools: [some McpToolSwitch], on isOn: Bool
    ) -> [String: Bool] {
        var next = states
        for tool in tools {
            next[tool.name] = isOn == tool.startsOn ? nil : isOn
        }
        return next
    }

    /// The tools that Restore Defaults would change.
    public static func changed<Tool: McpToolSwitch>(_ states: [String: Bool], _ tools: [Tool]) -> [Tool] {
        tools.filter { isOn($0, states) != $0.startsOn }
    }

    /// These tools as they start; the others stay.
    public static func restored(_ states: [String: Bool], _ tools: [some McpToolSwitch]) -> [String: Bool] {
        let names = Set(tools.map(\.name))
        return states.filter { !names.contains($0.key) }
    }

    /// The tools with every word of the filter in their name, title, description or category.
    public static func filtered(_ tools: [McpToolInfo], by filter: String) -> [McpToolInfo] {
        let words = filter.lowercased().split(whereSeparator: \.isWhitespace)
        return tools.filter { tool in
            let text = "\(tool.name) \(tool.title) \(tool.description) \(tool.category)".lowercased()
            return words.allSatisfy { text.contains($0) }
        }
    }

    public struct Group: Equatable, Sendable {
        public let category: String
        public let tools: [McpToolInfo]
    }

    /// By category, one nobody knows last, and by title in each.
    public static func groups(_ tools: [McpToolInfo]) -> [Group] {
        let rank = { (category: String) in categories.firstIndex(of: category) ?? categories.count }
        return Dictionary(grouping: tools, by: \.category)
            .sorted { (rank($0.key), $0.key) < (rank($1.key), $1.key) }
            .map { category, tools in
                Group(category: category, tools: tools.sorted { $0.title.lowercased() < $1.title.lowercased() })
            }
    }

    public static func badge(of tool: McpToolInfo) -> String {
        if tool.destructive {
            return "destructive"
        }
        return tool.readOnly ? "read only" : "can change files"
    }

    /// "31 of 58 tools on"
    public static func countLabel(on count: Int, of total: Int) -> String {
        "\(count) of \(total) \(total == 1 ? "tool" : "tools") on"
    }
}
