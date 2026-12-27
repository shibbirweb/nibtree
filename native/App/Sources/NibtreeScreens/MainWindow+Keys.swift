import AppKit
import NibtreeKit
import NibtreeUI

/// The keys of the code editor (`commandKeys` and `codeKeymap` of the current app).
extension MainWindow {
    /// Keys an editor has beside the ones in the menu, whatever those are now.
    private static let moreKeys: [(keys: Keybinding, command: CommandId)] = [
        (Keybinding(code: "KeyA", control: true, shift: true), .codeBlockComment),
        (Keybinding(code: "KeyG", option: true, command: true), .codeGoToLine),
        (Keybinding(code: "F3"), .editFindNext), (Keybinding(code: "F3", shift: true), .editFindPrevious),
    ]

    /// A key in the text of an editor, before the editor sees it: a command runs, with the keys it has now. Letters are
    /// not looked up.
    func runEditorKey(_ event: NSEvent) -> Bool {
        let held = event.modifierFlags.intersection([.command, .control, .option])
        guard event.type == .keyDown, !held.isEmpty || Self.functionKeys.contains(event.keyCode) else {
            return false
        }
        let press = PressedKey(event)
        // With a selection the editor has these keys before the Log.
        if press.matches(Keybinding(code: "KeyL", shift: true, command: true)),
            (texts.keyboardPane as? EditorCodePane)?.code.finder.selectSame() == true {
            return true
        }
        let state = MenuState(menuInputs)
        let isDialogOpen = isDialogOpen
        let isEnabled = { (command: CommandId) -> Bool in
            self.commands.has(command) && state.isEnabled(command) && (!isDialogOpen || command.worksInDialogs)
        }
        let custom = ShortcutSettings.usable(settings.preferences[Preferences.keybindings])
        let route = KeyRouter(custom).route(
            press, owner: .codeEditor, isDialogOpen: isDialogOpen, isEnabled: isEnabled)
        if case .run(let command) = route {
            commands.run(command)
            return true
        }
        if route == .system, let more = Self.moreKeys.first(where: { press.matches($0.keys) }),
            isEnabled(more.command) {
            commands.run(more.command)
            return true
        }
        return false
    }

    /// A key in the find bar of an editor that is one of Find, with the keys it has now. The others are the menu's.
    func runFindKey(_ event: NSEvent) -> Bool {
        let state = MenuState(menuInputs)
        let isDialogOpen = isDialogOpen
        let custom = ShortcutSettings.usable(settings.preferences[Preferences.keybindings])
        let route = KeyRouter(custom).route(
            PressedKey(event), owner: .textField, isDialogOpen: isDialogOpen,
            isEnabled: { CommandId.findCommands.contains($0) && state.isEnabled($0) })
        guard !isDialogOpen, case .run(let command) = route, CommandId.findCommands.contains(command) else {
            return false
        }
        commands.run(command)
        return true
    }

    /// F1 to F12.
    private static let functionKeys: Set<UInt16> = [122, 120, 99, 118, 96, 97, 98, 100, 101, 109, 103, 111]
}
