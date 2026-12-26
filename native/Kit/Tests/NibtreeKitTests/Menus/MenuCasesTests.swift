import Testing

@testable import NibtreeKit

/// The menu bar beside the current app's, by the files that both apps read. "Nibtree" is the one word that differs.
@Suite("Menu bar as in the current app")
struct MenuCasesTests {
    @Test("every item, its words, keys and place", arguments: [MenuMode.app, .mergeTool])
    func menus(mode: MenuMode) throws {
        let wanted = try MenuCases.lines("menu-cases.json", mode.rawValue)
        #expect(wanted.count > 30)
        #expect(MenuCases.lines(MenuSpec.menus(mode, appName: "Nibtree")) == wanted)
    }

    @Test("every command with its usual keys")
    func commands() throws {
        let commands = CommandRegistry.build(from: MenuSpec.menus(appName: "Nibtree"))
        let wanted = try MenuCases.lines("command-cases.json", "commands")
        #expect(wanted.count == CommandId.allCases.count)
        #expect(MenuCases.lines(commands) == wanted)
    }

    @Test("the Shortcuts window, also with custom keys")
    func shortcuts() throws {
        let custom: CustomKeys = [
            .gitPush: "F5", .viewSidebar: .removed, .navGoBack: "Ctrl+[", .terminalNew: .removed,
        ]
        let usual = ShortcutHelp.sections([:], appName: "Nibtree")
        let changed = ShortcutHelp.sections(custom, appName: "Nibtree")
        let wantedUsual = try MenuCases.lines("shortcut-cases.json", "usual")
        let wantedChanged = try MenuCases.lines("shortcut-cases.json", "custom")
        #expect(MenuCases.lines(usual) == wantedUsual)
        #expect(MenuCases.lines(changed) == wantedChanged)
    }

    @Test("what is on, checked, hidden and renamed", arguments: ["menu-state-cases.json", "menu-git-cases.json"])
    func states(name: String) throws {
        let windows = try MenuCases.windows(name)
        let usual = try #require(windows.first)
        let usualLines = MenuCases.lines(MenuState(try MenuInputs(reading: usual.inputs)))
        #expect(windows.count > 10)
        #expect(usualLines == usual.items)
        let known = Set(usualLines)
        for window in windows.dropFirst() {
            let inputs = try MenuInputs(reading: usual.inputs + window.inputs)
            let lines = MenuCases.lines(MenuState(inputs))
            #expect(lines.filter { !known.contains($0) } == window.items, "\(window.what)")
        }
    }
}
