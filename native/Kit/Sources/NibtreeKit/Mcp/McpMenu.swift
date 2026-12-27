/// A command of the menu bar for `list_menu_commands` (`src/lib/mcp/menuCommands.ts`).
struct McpMenuCommand: Hashable, Sendable {
    let command: CommandId
    /// The item's words as they are now, "Push (2 ahead)..." for example.
    let label: String
    /// "Git > Current File".
    let menuPath: String
    let keys: String?
    let isEnabled: Bool
    /// Nil for an item without a check mark.
    let isChecked: Bool?
    /// False while the menu leaves it out.
    let isVisible: Bool

    /// Every item once, in menu order. `custom` are the keys that someone chose, `has` says whether the window can do
    /// a command at all.
    static func all(
        in menus: [TopMenu], _ inputs: MenuInputs, custom: CustomKeys = [:], has: (CommandId) -> Bool = { _ in true }
    ) -> [McpMenuCommand] {
        let state = MenuState(inputs)
        var commands: [McpMenuCommand] = []
        var known: Set<CommandId> = []
        func add(_ item: MenuItemSpec, _ menuPath: String) {
            guard known.insert(item.command).inserted else {
                return
            }
            let now = state[item.command]
            commands.append(
                McpMenuCommand(
                    command: item.command, label: now?.text ?? item.text, menuPath: menuPath,
                    keys: custom[item.command].map(\.keys) ?? item.keys,
                    isEnabled: has(item.command) && state.isEnabled(item.command),
                    isChecked: item.isCheck ? now?.isChecked ?? false : nil,
                    isVisible: state.isVisible(item.command) && !CommandId.leftOut.contains(item.command)))
        }
        func walk(_ entries: [MenuEntry], _ menuPath: String) {
            for entry in entries {
                switch entry {
                case .command(let item): add(item, menuPath)
                case .nested(let submenu): walk(submenu.entries, "\(menuPath) > \(submenu.text)")
                case .recentThings(let text, let clear): add(clear, "\(menuPath) > \(text)")
                case .system, .separator: break
                }
            }
        }
        for menu in menus {
            walk(menu.entries, menu.text)
        }
        return commands
    }

    var json: JSONValue {
        var fields: [String: JSONValue] = [
            "action": .string(command.rawValue), "label": .string(label), "menuPath": .string(menuPath),
            "accelerator": .maybe(keys), "enabled": .bool(isEnabled), "visible": .bool(isVisible),
            "editorCommand": .bool(command.isEditorCommand),
        ]
        if let isChecked {
            fields["checked"] = .bool(isChecked)
        }
        return .object(fields)
    }
}

extension McpWindow {
    /// The menu bar as this window has it now.
    var menuCommands: [McpMenuCommand] {
        McpMenuCommand.all(
            in: MenuSpec.menus(), menuInputs(),
            custom: ShortcutSettings.usable(settings.preferences[Preferences.keybindings]), has: has)
    }
}
