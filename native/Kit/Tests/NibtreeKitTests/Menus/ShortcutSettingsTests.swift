import Testing

@testable import NibtreeKit

/// The macOS cases of `shortcutSettings.test.ts`. What is read from the file is in `Fixtures/settings-cases.json`.
@Suite("Custom keys")
struct ShortcutSettingsTests {
    private func command(_ id: CommandId) throws -> CommandSpec {
        try #require(CommandRegistry.commands.first { $0.id == id })
    }

    private func binding(_ keys: String) throws -> Keybinding {
        try #require(Keybinding(keys: keys))
    }

    @Test("keeps the keys macOS owns, and asks for a key to hold")
    func problems() throws {
        #expect(ShortcutSettings.problem(try binding("Cmd+Q")) == "Reserved: macOS uses it to quit")
        #expect(ShortcutSettings.problem(try binding("CmdOrCtrl+C")) == "Reserved: Copy uses it")
        #expect(ShortcutSettings.problem(try binding("Ctrl+Q")) == nil)
        #expect(ShortcutSettings.problem(try binding("K")) == "Add Cmd, Ctrl or Option to this key")
        #expect(ShortcutSettings.problem(try binding("Shift+K")) != nil)
        #expect(ShortcutSettings.problem(try binding("F5")) == nil)
        #expect(ShortcutSettings.problem(try binding("Shift+F6")) == nil)
        #expect(ShortcutSettings.problem(try binding("Alt+Z")) == nil)
        let pad = Keybinding(code: "Numpad1", control: true)
        #expect(ShortcutSettings.problem(pad) == "This key cannot be used for a shortcut")
    }

    @Test("the keys in use are written one way, without reserved and bare ones")
    func usable() {
        let custom: CustomKeys = [
            .codeDuplicate: "Mod-Shift-d", .gitPush: "Cmd+Shift+U", .gitPull: "Option+P", .gitRebase: "Cmd+Q",
            .gitCommit: "K", .gitFetch: "F5", .gitMerge: .removed,
        ]
        #expect(
            ShortcutSettings.usable(custom) == [
                .codeDuplicate: "CmdOrCtrl+Shift+D", .gitPush: "CmdOrCtrl+Shift+U", .gitPull: "Alt+P",
                .gitFetch: "F5", .gitMerge: .removed,
            ])
    }

    @Test("a new key is kept, and the usual one again is no custom key")
    func changing() throws {
        let push = try command(.gitPush)
        let changed = ShortcutSettings.setting("F5", for: push, in: [:])
        #expect(changed == [.gitPush: "F5"])
        #expect(push.keys(changed) == "F5")
        #expect(ShortcutSettings.setting(nil, for: push, in: changed).isEmpty)
        let palette = try command(.viewCommandPalette)
        #expect(ShortcutSettings.setting("Cmd+Shift+P", for: palette, in: [.viewCommandPalette: "F1"]).isEmpty)
        let without = ShortcutSettings.setting(nil, for: palette, in: [:])
        #expect(without == [.viewCommandPalette: .removed])
        #expect(palette.keys(without) == nil)
        #expect(palette.keys([:]) == "CmdOrCtrl+Shift+P")
    }

    @Test("replacing takes the keys from the others")
    func replacing() throws {
        let next = ShortcutSettings.replacing(
            "CmdOrCtrl+D", for: try command(.codeDuplicate), in: [:],
            takenFrom: [try command(.codeSelectNextOccurrence)])
        #expect(next == [.codeDuplicate: "CmdOrCtrl+D", .codeSelectNextOccurrence: .removed])
    }

    @Test("finds who has the same keys, but not the pairs the app has on purpose")
    func conflicts() {
        #expect(ShortcutSettings.commands(with: "Cmd+Shift+P", in: [:]).map(\.id) == [.viewCommandPalette])
        #expect(ShortcutSettings.commands(with: "Cmd+Shift+P", besides: .viewCommandPalette, in: [:]).isEmpty)
        #expect(ShortcutSettings.commands(with: "Cmd+B", in: [.viewFilesPanel: .removed]).isEmpty)
        #expect(ShortcutSettings.commands(with: "Hyper", in: [:]).isEmpty)
        #expect(ShortcutSettings.conflicts([:]).isEmpty)
        let conflicts = ShortcutSettings.conflicts([.gitPush: "CmdOrCtrl+B"])
        #expect(conflicts[.gitPush]?.map(\.id) == [.viewFilesPanel])
        #expect(conflicts[.viewFilesPanel]?.map(\.id) == [.gitPush])
    }

    @Test("the rows of the settings: every command, by words, by keys, or only the changed ones")
    func rows() throws {
        let all = ShortcutRow.rows([:])
        #expect(all.count == CommandId.allCases.count)
        #expect(all.first { $0.command.id == .viewCommandPalette }?.keysText == "⇧⌘P")
        func ids(_ query: String) -> [CommandId] {
            ShortcutRow.rows([:], ShortcutRow.Filter(query: query)).map(\.command.id)
        }
        #expect(ids("command palette") == [.viewCommandPalette, .commandsClearRecent])
        #expect(ids("current file history").contains(.gitFileHistory))
        #expect(ids("⇧⌘P") == [.viewCommandPalette])
        #expect(ids("KEYBOARD") == [.helpShortcuts, .settingsKeyboardShortcuts])
        let same = ShortcutRow.rows(
            [.gitPush: "CmdOrCtrl+B"], ShortcutRow.Filter(keys: try binding("Cmd+B")))
        #expect(same.map(\.command.id) == [.viewFilesPanel, .gitPush])
        #expect(same.map(\.conflicts) == [["Git: Push"], ["View: Files Panel"]])
        let changed = ShortcutRow.rows(
            [.viewFilesPanel: "F2", .gitPush: .removed], ShortcutRow.Filter(changedOnly: true))
        #expect(changed.map(\.keysText) == ["F2", nil])
        #expect(changed.map(\.defaultText) == ["⌘B", nil])
    }

    @Test("the Shortcuts window finds rows by every word")
    func filter() {
        let all = ShortcutHelp.sections([:])
        let found = ShortcutHelp.filtered(all, by: "Terminal new").flatMap(\.rows).map(\.label)
        #expect(found.contains("New terminal"))
        #expect(ShortcutHelp.filtered(all, by: "F7").flatMap(\.rows).count == 2)
        #expect(ShortcutHelp.filtered(all, by: "no such shortcut").isEmpty)
        #expect(ShortcutHelp.filtered(all, by: "  ") == all)
    }
}
