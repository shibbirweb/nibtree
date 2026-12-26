import Foundation

@testable import NibtreeKit

/// The files of `Fixtures/` that `src/lib/menu/nativeCases.test.ts` makes from the current app's menu bar.
enum MenuCases {
    /// A window: what it shows, and how every item of its menu bar is.
    struct Window: Decodable {
        let what: String
        /// "tabCount=2", "repo.busy=true".
        let inputs: [String]
        /// "git.push: off, text Push...". After the first window only the items that differ from it.
        let items: [String]
    }

    private struct Windows: Decodable {
        let cases: [Window]
    }

    private static func data(_ name: String) throws -> Data {
        let tests = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
        return try Data(contentsOf: tests.appendingPathComponent("Fixtures/\(name)"))
    }

    static func lines(_ name: String, _ key: String) throws -> [String] {
        try CoreJSON.decode(JSONValue.self, from: data(name))[key]?.texts ?? []
    }

    static func windows(_ name: String) throws -> [Window] {
        try CoreJSON.decode(Windows.self, from: data(name)).cases
    }

    // MARK: Writing Swift's side the same way

    static func lines(_ menus: [TopMenu]) -> [String] {
        menus.flatMap { menu in
            let role = menu.role == .app ? nil : menu.role
            return ["# \(menu.text)" + (role.map { " | \($0.rawValue)" } ?? "")] + lines(menu.entries, "  ")
        }
    }

    private static func lines(_ entries: [MenuEntry], _ indent: String) -> [String] {
        entries.flatMap { entry -> [String] in
            switch entry {
            case .command(let item):
                let check = item.isCheck ? " | check" : ""
                return ["\(indent)\(item.text) | \(item.command.rawValue) | \(item.keys ?? "-")\(check)"]
            case .system(let item, let text):
                return ["\(indent)* \(item.rawValue) | \(text ?? "-")"]
            case .separator(let visibleWith):
                return ["\(indent)---\(only(visibleWith))"]
            case .nested(let submenu):
                return ["\(indent)> \(submenu.text)\(only(submenu.visibleWith))"]
                    + lines(submenu.entries, indent + "  ")
            case .recentThings(let text, let clear):
                return ["\(indent)>> \(text)"] + lines([.command(clear)], indent + "  ")
            }
        }
    }

    private static func only(_ commands: [CommandId]) -> String {
        commands.isEmpty ? "" : " with " + commands.map(\.rawValue).joined(separator: ", ")
    }

    static func lines(_ commands: [CommandSpec]) -> [String] {
        commands.map { command in
            let kinds = [
                command.id.isEditorCommand ? "editor" : nil, command.isCheck ? "check" : nil,
                command.needsWorkspace ? "workspace" : nil, command.isInPalette ? nil : "no palette",
            ]
            let words = [command.id.rawValue, command.label, command.defaultKeys ?? "-"] + kinds.compactMap { $0 }
            return words.joined(separator: " | ")
        }
    }

    static func lines(_ sections: [ShortcutHelpSection]) -> [String] {
        sections.flatMap { section in
            ["# \(section.title)"]
                + section.rows.map { row in
                    let keys = row.keys.joined(separator: " or ")
                    return "\(row.label) | \(keys) | \(row.context.isEmpty ? "-" : row.context)"
                }
        }
    }

    static func lines(_ state: MenuState) -> [String] {
        CommandId.allCases.filter(\.isInMenuBar).map { command in
            guard let item = state[command] else {
                return "\(command.rawValue): same"
            }
            var words = [item.isEnabled ? "on" : "off"]
            words += item.isChecked == true ? ["checked"] : []
            words += item.isVisible ? [] : ["hidden"]
            words += item.text.map { ["text \($0)"] } ?? []
            return "\(command.rawValue): \(words.joined(separator: ", "))"
        }
    }
}
