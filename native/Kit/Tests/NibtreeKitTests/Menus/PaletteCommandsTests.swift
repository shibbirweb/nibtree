import Testing

@testable import NibtreeKit

/// The cases of `registry.test.ts` for the Command Palette, and its order in the current app (`search-cases.json`).
@Suite("Command Palette")
struct PaletteCommandsTests {
    private let views: [CommandView]

    init() throws {
        let window = try #require(try MenuCases.windows("menu-state-cases.json").first)
        let commands = CommandRegistry.build(from: MenuSpec.menus(appName: "Nibtree"))
        views = CommandView.all(commands, inputs: try MenuInputs(reading: window.inputs))
    }

    private func ids(_ query: String, recent: [String] = []) -> [String] {
        let list = PaletteCommands(views, query: query, recent: recent)
        return (list.recent + list.others).map(\.id.rawValue)
    }

    @Test(
        "lists the commands in the order of the current app",
        arguments: ["", "git", "git push", "fetch", "sc", "o", "file: ", "close", "> ", "toggle case", "zzz"])
    func order(query: String) throws {
        let recent = try MenuCases.lines("search-cases.json", "recent")
        let wanted = try MenuCases.lines("search-cases.json", "palette \(query)")
        #expect(recent.count == 4)
        #expect(ids(query, recent: recent) == wanted)
        #expect(wanted.isEmpty == (query == "zzz"))
    }

    @Test("the ones used recently come first, then the others, the ones that are off last")
    func recent() {
        let list = PaletteCommands(views, query: " ", recent: ["git.pull", "git.push", "unknown.command"])
        #expect(list.recent.map(\.id) == [.gitPull, .gitPush])
        #expect(!list.others.contains { $0.id == .gitPush || $0.id == .viewCommandPalette })
        let on = list.others.prefix { $0.isEnabled }
        #expect(!on.isEmpty)
        #expect(list.others.dropFirst(on.count).allSatisfy { !$0.isEnabled })
    }

    @Test("marks what matches, with the keys as macOS writes them")
    func marks() throws {
        let push = try #require(PaletteCommands(views, query: "git push", recent: []).others.first)
        #expect(push.id == .gitPush)
        #expect(push.category.ranges == [0..<3])
        #expect(push.title.ranges == [0..<4])
        let settings = try #require(PaletteCommands(views, query: "settings", recent: []).others.first)
        #expect(settings.id == .appSettings)
        #expect(settings.keys == "⌘,")
        let comment = PaletteCommands(views, query: "comment", recent: []).others.first { $0.id == .codeLineComment }
        #expect(comment?.isEnabled == false)
        #expect(comment?.reason == "Needs a text editor")
    }

    @Test("a command used recently wins when it is close")
    func lift() {
        #expect(ids("fetch").first == "git.fetchCurrent")
        #expect(ids("fetch", recent: ["git.fetch"]).first == "git.fetch")
    }

    @Test("a command that this app does not have yet is off, and says so")
    func waiting() {
        var inputs = MenuInputs()
        inputs.folderCount = 1
        let list = CommandView.inPalette(inputs, custom: [.navGoBack: "F6"]) { $0 != .navGoBack }
        let back = list.first { $0.command.id == .navGoBack }
        #expect(back?.isEnabled == false)
        #expect(back?.reason == "Not in Nibtree Native yet")
        #expect(back?.keys == "F6")
        // A reason of its own stays.
        #expect(list.first { $0.command.id == .codeLineComment }?.reason == "Needs a text editor")
        #expect(!list.contains { $0.command.id == .viewClearCache })
    }

    @Test("sorts signs, digits and letters as English does")
    func labels() {
        let labels = ["b", "a", "B", "A b", "Ab", "a:", "a>", "1", "(", "File > Open Recent: Clear", "File: Zoom"]
        #expect(
            labels.sorted { LabelOrder($0) < LabelOrder($1) } == [
                "(", "1", "a", "A b", "a:", "a>", "Ab", "b", "B", "File > Open Recent: Clear", "File: Zoom",
            ])
    }

    @Test("a command that ran is the first of the recent ones, once")
    func remembers() {
        var state = WindowState()
        state.rememberCommand(.gitPush)
        state.rememberCommand(.gitPull)
        state.rememberCommand(.gitPush)
        #expect(state.recentCommands == ["git.push", "git.pull"])
        for command in CommandId.allCases {
            state.rememberCommand(command)
        }
        #expect(state.recentCommands.count == WindowState.mostRecentCommands)
    }
}
