/// A command of the menu bar, or one that no menu shows (`src/lib/commands/registry.ts`).
public struct CommandSpec: Hashable, Sendable {
    public let id: CommandId
    /// As the menu says it, without the dots at the end.
    public let title: String
    /// The menu it is in, with its submenus: "Git > Current File".
    public let category: String
    public let defaultKeys: String?
    /// It has a check mark in the menu.
    public let isCheck: Bool
    /// It needs an open folder. For an item of the menu bar `MenuState` says so.
    public let needsWorkspace: Bool

    /// The Command Palette lists it. That one itself would only open again.
    public var isInPalette: Bool { id != .viewCommandPalette }

    /// "Git > Current File: Show History".
    public var label: String { "\(category): \(title)" }
}

/// Every command with its words and keys, so that the menu bar, the Shortcuts window, the settings and the Command
/// Palette always agree.
public enum CommandRegistry {
    /// The commands of the app's window.
    public static let commands: [CommandSpec] = build(from: MenuSpec.menus())

    /// Shift+Cmd+G is Find Previous in the Edit menu, and shows Changes when no editor has the keyboard.
    static let windowKeys: [CommandId: String] = [.viewChanges: "CmdOrCtrl+Shift+G"]

    static let appCommands: [CommandSpec] = [
        app(.navGoBack, "Go Back", in: "Go", "Ctrl+-"),
        app(.navGoForward, "Go Forward", in: "Go", "Ctrl+Shift+-"),
        app(.terminalNew, "New Terminal", in: "Terminal", "Ctrl+Shift+`"),
        app(.searchFiles, "Search Everywhere: Files", in: "Edit", "CmdOrCtrl+Shift+O"),
        app(.commandsClearRecent, "Clear Recently Used", in: "Command Palette", nil, needsWorkspace: false),
        app(.settingsKeyboardShortcuts, "Open Keyboard Shortcuts", in: "Preferences", nil, needsWorkspace: false),
    ]

    private static func app(
        _ id: CommandId, _ title: String, in category: String, _ keys: String?, needsWorkspace: Bool = true
    ) -> CommandSpec {
        CommandSpec(
            id: id, title: title, category: category, defaultKeys: keys, isCheck: false,
            needsWorkspace: needsWorkspace)
    }

    /// Every item of the menus in their order, then the others.
    static func build(from menus: [TopMenu]) -> [CommandSpec] {
        var found: [CommandSpec] = []
        func add(_ item: MenuItemSpec, in category: String) {
            found.append(
                CommandSpec(
                    id: item.command, title: title(item.text), category: category,
                    defaultKeys: item.keys ?? windowKeys[item.command], isCheck: item.isCheck, needsWorkspace: false))
        }
        func walk(_ entries: [MenuEntry], in category: String) {
            for entry in entries {
                switch entry {
                case .command(let item): add(item, in: category)
                case .nested(let submenu): walk(submenu.entries, in: "\(category) > \(submenu.text)")
                case .recentThings(let text, let clear): add(clear, in: "\(category) > \(text)")
                case .system, .separator: break
                }
            }
        }
        for menu in menus {
            walk(menu.entries, in: menu.role == .app ? "App" : menu.text)
        }
        return found + appCommands
    }

    /// "Commit..." as "Commit".
    static func title(_ menuText: String) -> String {
        menuText.hasSuffix("...") ? String(menuText.dropLast(3)) : menuText
    }
}

/// A command as it is now, for the Command Palette.
public struct CommandView: Hashable, Sendable {
    public let command: CommandSpec
    /// "Push (2 ahead)" while there is something to push.
    public let title: String
    public let keys: String?
    public let isEnabled: Bool
    public let isChecked: Bool?
    /// Why it cannot run now.
    public let reason: String?

    /// Every command but the ones the menu bar hides now.
    public static func all(
        _ commands: [CommandSpec] = CommandRegistry.commands, inputs: MenuInputs, custom: CustomKeys = [:]
    ) -> [CommandView] {
        let state = MenuState(inputs)
        return commands.filter { state.isVisible($0.id) }.map { command in
            let item = state[command.id]
            let isEnabled = command.needsWorkspace ? inputs.folderCount > 0 : state.isEnabled(command.id)
            return CommandView(
                command: command, title: item?.text.map(CommandRegistry.title) ?? command.title,
                keys: command.keys(custom), isEnabled: isEnabled,
                isChecked: command.isCheck ? item?.isChecked ?? false : nil,
                reason: isEnabled ? nil : command.reason(inputs))
        }
    }
}
