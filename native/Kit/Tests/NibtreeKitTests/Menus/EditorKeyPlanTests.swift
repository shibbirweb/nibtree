import Testing

@testable import NibtreeKit

/// What custom keys change inside an editor: the cases of `src/lib/commands/editorKeyPlan.test.ts`. The current app
/// works out a plan for CodeMirror; here `KeyRouter` is asked for each key before the editor sees it.
@Suite("Editor key plan")
struct EditorKeyPlanTests {
    /// What a key does with the caret in an editor. `.system` and `.view`: the editor gets it, and has no key of its
    /// own for a command.
    private func route(_ keys: String, _ custom: CustomKeys = [:]) throws -> KeyRoute {
        let binding = try #require(Keybinding(keys: keys))
        let press = PressedKey(typed: binding.letter ?? "", binding)
        return KeyRouter(custom).route(press, owner: .codeEditor, isDialogOpen: false) { _ in true }
    }

    @Test("without custom keys the menu's keys run, and the Navigation Bar's too")
    func usual() throws {
        #expect(try route("Cmd+/") == .run(.codeLineComment))
        #expect(try route("Cmd+Alt+/") == .run(.codeBlockComment))
        #expect(try route("Cmd+D") == .run(.codeSelectNextOccurrence))
        #expect(try route("Cmd+Shift+D") == .run(.codeDuplicate))
        #expect(try route("Alt+Up") == .run(.codeMoveLineUp))
        #expect(try route("Ctrl+Shift+J") == .run(.codeJoinLines))
        #expect(try route("Cmd+L") == .run(.codeGoToLine))
        #expect(try route("Cmd+Up") == .run(.editNavigationBar))
        #expect(try route("Cmd+Left") == .system)
        #expect(try route("Cmd+C") == .system)
    }

    @Test("an editor command's new key runs it, and its old one does nothing")
    func moved() throws {
        let custom: CustomKeys = [.codeDuplicate: "CmdOrCtrl+Alt+D"]
        #expect(try route("Cmd+Alt+D", custom) == .run(.codeDuplicate))
        #expect(try route("Cmd+Shift+D", custom) == .system)
    }

    @Test("two editor commands can change places")
    func swapped() throws {
        let custom: CustomKeys = [
            .codeDuplicate: "CmdOrCtrl+D", .codeSelectNextOccurrence: "CmdOrCtrl+Shift+D",
        ]
        #expect(try route("Cmd+D", custom) == .run(.codeDuplicate))
        #expect(try route("Cmd+Shift+D", custom) == .run(.codeSelectNextOccurrence))
    }

    @Test("a freed key goes to the window's command that has it now; when both have it, the editor's wins")
    func handedOver() throws {
        let freed: CustomKeys = [.codeSelectNextOccurrence: .removed, .gitPush: "CmdOrCtrl+D"]
        #expect(try route("Cmd+D", freed) == .run(.gitPush))
        #expect(try route("Cmd+D", [.gitPush: "CmdOrCtrl+D"]) == .run(.codeSelectNextOccurrence))
        #expect(try route("Cmd+Up", [.codeDuplicate: "Cmd+Up"]) == .run(.codeDuplicate))
    }

    @Test("a window command's custom key works in an editor")
    func window() throws {
        #expect(try route("Cmd+I", [.viewSidebar: "CmdOrCtrl+I"]) == .run(.viewSidebar))
        #expect(try route("Alt+Left", [.viewSidebar: "Alt+Left"]) == .run(.viewSidebar))
    }
}
