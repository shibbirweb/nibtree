import Testing

@testable import NibtreeKit

/// Who gets a key: a command, the view with the keyboard, or macOS.
@Suite("Key routes")
struct KeyRouterTests {
    private func press(_ keys: String) throws -> PressedKey {
        let binding = try #require(Keybinding(keys: keys))
        return PressedKey(typed: binding.letter ?? "", binding)
    }

    private func route(
        _ keys: String, _ custom: CustomKeys = [:], owner: KeyboardOwner = .nobody, dialog: Bool = false,
        off: Set<CommandId> = []
    ) throws -> KeyRoute {
        KeyRouter(custom).route(try press(keys), owner: owner, isDialogOpen: dialog) { !off.contains($0) }
    }

    @Test("a command runs by its usual or its custom key")
    func commands() throws {
        #expect(try route("Cmd+Shift+P") == .run(.viewCommandPalette))
        #expect(try route("Cmd+P") == .run(.editGoToFile))
        #expect(try route("Cmd+Shift+J", [.gitPush: "CmdOrCtrl+Shift+J"]) == .run(.gitPush))
        #expect(try route("Cmd+Shift+P", [.viewCommandPalette: .removed]) == .system)
        #expect(try route("Cmd+Q") == .system)
        #expect(try route("Cmd+Shift+P", off: [.viewCommandPalette]) == .view)
    }

    @Test("of two commands with a key the editor's runs in an editor, the other one elsewhere")
    func shared() throws {
        #expect(try route("Cmd+Shift+G") == .run(.editFindPrevious))
        #expect(try route("Cmd+Shift+G", off: [.editFindPrevious]) == .run(.viewChanges))
        // A custom key that another command has: the first in the menu bar that can run.
        let custom: CustomKeys = [.gitPush: "CmdOrCtrl+B"]
        #expect(try route("Cmd+B", custom) == .run(.viewFilesPanel))
        #expect(try route("Cmd+B", custom, off: [.viewFilesPanel]) == .run(.gitPush))
        let editor: CustomKeys = [.codeDuplicate: "CmdOrCtrl+B"]
        #expect(try route("Cmd+B", editor) == .run(.codeDuplicate))
    }

    @Test("a text field keeps its editing keys, whatever has them")
    func textField() throws {
        let custom: CustomKeys = [.gitPush: "CmdOrCtrl+A", .editSelectAll: .removed]
        #expect(try route("Cmd+A", custom, owner: .textField) == .run(.editSelectAll))
        #expect(try route("Cmd+A", custom) == .run(.gitPush))
        #expect(try route("Cmd+Z", owner: .textField) == .run(.editUndo))
        #expect(try route("Shift+Cmd+Z", owner: .textField) == .run(.editRedo))
        #expect(try route("Cmd+V", owner: .textField) == .system)
        #expect(try route("Cmd+Up") == .run(.editNavigationBar))
        #expect(try route("Cmd+Up", owner: .textField) == .view)
        #expect(try route("Alt+Shift+Left", owner: .textField) == .view)
        #expect(try route("Cmd+S", owner: .textField) == .run(.fileSave))
    }

    @Test("a view's own key stays with it")
    func view() throws {
        #expect(try route("Cmd+K", owner: .view) == .view)
        #expect(try route("Cmd+K") == .run(.gitCommit))
    }

    @Test("a dialog lets only typing and macOS's own keys through")
    func dialog() throws {
        #expect(try route("Cmd+S", dialog: true) == .view)
        #expect(try route("Cmd+Shift+W", dialog: true) == .view)
        #expect(try route("Cmd+A", dialog: true) == .run(.editSelectAll))
        #expect(try route("Cmd+A", owner: .textField, dialog: true) == .run(.editSelectAll))
        #expect(try route("Cmd+Q", dialog: true) == .system)
    }
}
