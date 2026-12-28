/// Who has the keyboard, for the keys that both it and a menu use.
public enum KeyboardOwner: Hashable, Sendable {
    case nobody
    case textField
    /// The text of a code editor, whose keys are commands.
    case codeEditor
    /// A view that said this key is its own, such as an editor.
    case view
}

/// What happens with a key that was pressed.
public enum KeyRoute: Hashable, Sendable {
    case run(CommandId)
    /// The view with the keyboard gets it.
    case view
    /// No command of the app has it: macOS looks in its own items (Quit, Copy) and then asks the view.
    case system
}

/// Decides between the menu bar and the view that has the keyboard. The current app's page sees a key before its menu
/// (`src/lib/views/workspaceShortcuts.ts`); AppKit asks the menu first, so the menu has to leave a key alone.
public struct KeyRouter: Sendable {
    /// Each command with its keys now, in the order of the menus.
    private let bindings: [(id: CommandId, keys: Keybinding)]

    /// `custom` are keys that work (`ShortcutSettings.usable`).
    public init(_ custom: CustomKeys, commands: [CommandSpec] = CommandRegistry.commands) {
        bindings = commands.compactMap { command -> (id: CommandId, keys: Keybinding)? in
            guard let keys = command.keys(custom).flatMap({ Keybinding(keys: $0) }) else {
                return nil
            }
            return (id: command.id, keys: keys)
        }
    }

    /// The commands with these keys, in the order of the menus.
    func commands(for press: PressedKey) -> [CommandId] {
        bindings.filter { press.matches($0.keys) }.map { $0.id }
    }

    /// Of several commands with these keys the first that can run now does, one of the editor before the others: it is
    /// only on in an editor.
    public func route(
        _ press: PressedKey, owner: KeyboardOwner, isDialogOpen: Bool, isEnabled: (CommandId) -> Bool
    ) -> KeyRoute {
        if owner == .view {
            return .view
        }
        if owner == .textField, let route = Self.typing(press) {
            return route
        }
        let candidates = commands(for: press)
        guard !candidates.isEmpty else {
            return .system
        }
        let runnable = candidates.filter { (!isDialogOpen || $0.worksInDialogs) && isEnabled($0) }
        return (runnable.first { $0.isEditorCommand } ?? runnable.first).map(KeyRoute.run) ?? .view
    }

    /// What a text field does itself, whatever command was given the same keys.
    private static func typing(_ press: PressedKey) -> KeyRoute? {
        let edits: [(Keybinding, KeyRoute)] = [
            (Keybinding(code: "KeyA", command: true), .run(.editSelectAll)),
            (Keybinding(code: "KeyZ", command: true), .run(.editUndo)),
            (Keybinding(code: "KeyZ", shift: true, command: true), .run(.editRedo)),
            (Keybinding(code: "KeyC", command: true), .system),
            (Keybinding(code: "KeyV", command: true), .system),
            (Keybinding(code: "KeyX", command: true), .system),
        ]
        if let edit = edits.first(where: { press.matches($0.0) }) {
            return edit.1
        }
        // The caret's keys: by word, to the end of the line or the text, and the same with Shift.
        let isArrow = press.binding.code.hasPrefix("Arrow")
        return isArrow && (press.binding.command || press.binding.option) ? .view : nil
    }
}
