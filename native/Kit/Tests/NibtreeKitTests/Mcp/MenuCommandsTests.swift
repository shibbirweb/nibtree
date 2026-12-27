import Testing

@testable import NibtreeKit

/// The cases of `src/lib/mcp/menuCommands.test.ts`.
@Suite("Menu commands for the MCP tools")
struct MenuCommandsTests {
    private let inputs: MenuInputs = {
        var inputs = MenuInputs()
        var repository = MenuInputs.Repository()
        (repository.ahead, repository.branch, repository.changes, repository.remotes) = (2, "main", 1, 1)
        inputs.folderCount = 1
        inputs.repository = repository
        inputs.theme = .dark
        return inputs
    }()

    private func commands(
        _ mode: MenuMode = .app, custom: CustomKeys = [:], has: (CommandId) -> Bool = { _ in true }
    ) -> [CommandId: McpMenuCommand] {
        var inputs = inputs
        inputs.mode = mode
        let all = McpMenuCommand.all(in: MenuSpec.menus(mode), inputs, custom: custom, has: has)
        #expect(Set(all.map(\.command)).count == all.count)
        return Dictionary(uniqueKeysWithValues: all.map { ($0.command, $0) })
    }

    @Test("every action of the menu bar once, with its place, words and keys")
    func places() {
        let commands = commands()
        #expect(Set(commands.keys) == Set(McpTools.commands))
        #expect(commands[.gitFileCommit]?.menuPath == "Git > Current File")
        #expect(commands[.fileClearRecent]?.menuPath == "File > Open Recent")
        #expect(commands[.gitPush]?.label == "Push (2 ahead)...")
        #expect(commands[.fileSave]?.keys == "CmdOrCtrl+S")
        #expect(commands[.helpMcpTools]?.menuPath == "Help")
    }

    @Test("on, checked and shown")
    func states() {
        let commands = commands()
        #expect(commands[.fileSave]?.isEnabled == false)
        #expect(commands[.gitFetch]?.isEnabled == true)
        #expect(commands[.viewThemeDark]?.isChecked == true)
        #expect(commands[.viewThemeLight]?.isChecked == false)
        #expect(commands[.gitFetch]?.json["checked"] == nil)
        #expect(commands[.gitSkipCommit]?.isVisible == false)
        #expect(commands[.helpDocs]?.isEnabled == true)
        #expect(commands[.viewClearCache]?.isVisible == false)
        #expect(commands[.codeLineComment]?.json["editorCommand"] == .bool(true))
        #expect(commands[.gitFetch]?.json["editorCommand"] == .bool(false))
    }

    @Test("a command that waits for a later part is off")
    func waiting() {
        let commands = commands(has: { CommandId.waiting[$0] == nil })
        #expect(commands[.gitFetch]?.isEnabled == false)
        #expect(commands[.helpDocs]?.isEnabled == true)
    }

    @Test("the merge tool's window has only its own items")
    func mergeTool() {
        let commands = commands(.mergeTool)
        #expect(commands[.gitFetch] == nil)
        #expect(commands[.editFind] != nil)
    }

    @Test("the keys that someone chose")
    func customKeys() {
        let commands = commands(custom: [.gitPush: "F5", .fileSave: .removed])
        #expect(commands[.gitPush]?.keys == "F5")
        #expect(commands[.fileSave]?.json["accelerator"] == .null)
        #expect(commands[.fileSaveAll]?.keys == "CmdOrCtrl+Alt+S")
    }
}
