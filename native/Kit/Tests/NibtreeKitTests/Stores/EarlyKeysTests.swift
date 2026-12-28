import Testing

@testable import NibtreeKit

/// Keys that are typed while Back is on its way to a file, whose read the test holds back.
@Suite("Keys before their view", .serialized)
@MainActor
struct EarlyKeysTests {
    private final class Typed {
        var keys: [String] = []
        /// Stands for the view with the keyboard.
        var holder: AnyObject?
    }

    private struct Playing {
        let window: TextsPlayer
        let navigation: NavigationStore
        let early: EarlyKeys<String>
        let typed: Typed
    }

    /// "a.ts" is closed and slow to read, "b.ts" and "c.ts" are open, and "b.ts" shows.
    private func start(limit: Duration = .seconds(20)) async throws -> Playing {
        let window = try await TextsPlayer()
        window.player.disk["/w/c.ts"] = DiskText(text: "one\ntwo\n")
        let navigation = NavigationStore(texts: window.texts)
        let (early, typed) = (EarlyKeys<String>(limit: limit), Typed())
        early.waits = { [navigation, texts = window.texts] in
            (navigation.isTraveling ? [.step(navigation.stepTurn)] : []) + (texts.comingText.map { [.text($0)] } ?? [])
        }
        early.isLeft = { [navigation] wait in
            if case .step = wait { navigation.isLeft } else { false }
        }
        early.hasCome = { [navigation, texts = window.texts] wait in
            if case .step = wait { navigation.hasCome } else { texts.hasKeyboardInShown }
        }
        early.deliver = { [typed] in typed.keys += $0 }
        for name in ["c.ts", "a.ts", "b.ts"] {
            try await window.open(name)
        }
        await window.tabs.close(["/w/a.ts"], in: window.tabs.groups.focused.id)
        window.player.holdsAlso = ["read_worktree_file"]
        return Playing(window: window, navigation: navigation, early: early, typed: typed)
    }

    /// Lets the slow file come.
    private func answer(_ playing: Playing) {
        playing.window.player.holdsAlso = []
        for call in playing.window.player.held {
            playing.window.player.answer(call)
        }
        playing.window.player.held = []
    }

    private func reading(_ playing: Playing) async {
        #expect(await eventually { !playing.window.player.held.isEmpty })
    }

    @Test("they wait for the file and go to it in their order; without a step none waits")
    func arriving() async throws {
        let playing = try await start()
        defer { playing.window.stop() }
        #expect(!playing.early.hold("x"))
        let step = playing.navigation.start(.navGoBack)
        #expect(playing.early.hold("x") && playing.early.hold("y"))
        await reading(playing)
        #expect(playing.early.hold("z") && playing.typed.keys.isEmpty)
        answer(playing)
        await step?.value
        #expect(await eventually { playing.typed.keys == ["x", "y", "z"] })
        #expect(!playing.early.hold("w"))
    }

    @Test("a Delete right after Back to a change goes nowhere, and one after a click on a row reaches the list")
    func toChange() async throws {
        let playing = try await start()
        defer { playing.window.stop() }
        let change = NavPlace.Change(repoRoot: "/w", path: "a.ts", area: .unstaged, line: 0)
        playing.navigation.showOther = { _ in
            try? await Task.sleep(for: .milliseconds(50))
            return .shown
        }
        playing.navigation.record(.change(change))
        playing.navigation.record(.change(NavPlace.Change(repoRoot: "/w", path: "b.ts", area: .unstaged, line: 0)))
        let step = playing.navigation.start(.navGoBack)
        #expect(playing.early.hold("delete"))
        await step?.value
        #expect(await eventually { !playing.early.isHolding })
        #expect(playing.typed.keys.isEmpty)
        // The press ends what is on its way, so the key is not held.
        playing.early.leave()
        #expect(!playing.early.hold("delete"))
    }

    @Test("another tab ends the waiting and the step at once: its keys are gone, later ones are not held")
    func otherTab() async throws {
        let playing = try await start()
        defer { playing.window.stop() }
        let step = playing.navigation.start(.navGoBack)
        #expect(playing.early.hold("x"))
        await reading(playing)
        playing.window.tabs.activate("/w/c.ts", in: 0)
        #expect(!playing.early.hold("y"))
        // The file is still not read.
        await step?.value
        #expect(!playing.navigation.isTraveling && playing.window.player.held.count == 1)
        answer(playing)
        try await Task.sleep(for: .milliseconds(100))
        #expect(playing.window.tabs.shown == "/w/c.ts" && playing.typed.keys.isEmpty)
    }

    @Test("a tab that is clicked before the disk said whether the file is there stays")
    func beforeTheAnswer() async throws {
        let playing = try await start()
        defer { playing.window.stop() }
        playing.window.player.holdsAlso = ["files_exist"]
        let step = playing.navigation.start(.navGoBack)
        await reading(playing)
        playing.window.tabs.activate("/w/c.ts", in: 0)
        await step?.value
        answer(playing)
        try await Task.sleep(for: .milliseconds(100))
        #expect(playing.window.tabs.shown == "/w/c.ts")
        #expect(!playing.window.tabs.all.contains { $0.path == "/w/a.ts" })
    }

    @Test("a press, and the keyboard in another view, end the waiting too")
    func otherView() async throws {
        let playing = try await start()
        defer { playing.window.stop() }
        let (typed, one, two) = (playing.typed, Typed(), Typed())
        playing.window.texts.keyboard.holder = { [typed] in typed.holder }
        typed.holder = one
        let step = playing.navigation.start(.navGoBack)
        #expect(playing.early.hold("x"))
        await reading(playing)
        // The text of the tab before is out of the window.
        typed.holder = nil
        #expect(playing.early.hold("y"))
        typed.holder = two
        #expect(!playing.early.hold("z"))
        typed.holder = nil
        #expect(!playing.early.hold("z"))
        answer(playing)
        await step?.value
        #expect(playing.typed.keys.isEmpty)
        playing.window.player.holdsAlso = ["read_worktree_file", "files_exist"]
        await playing.window.tabs.close(["/w/b.ts"], in: 0)
        let next = playing.navigation.start(.navGoForward)
        await reading(playing)
        #expect(playing.early.hold("x"))
        playing.early.leave()
        #expect(!playing.early.hold("y"))
        answer(playing)
        await next?.value
        try await Task.sleep(for: .milliseconds(50))
        #expect(playing.typed.keys.isEmpty)
    }

    @Test("when the time is up nothing more is held, and the late file moves nothing")
    func late() async throws {
        let playing = try await start(limit: .milliseconds(200))
        defer { playing.window.stop() }
        playing.navigation.limit = .milliseconds(400)
        let step = playing.navigation.start(.navGoBack)
        await reading(playing)
        #expect(playing.early.hold("x"))
        #expect(await eventually { !playing.early.isHolding })
        #expect(!playing.early.hold("y"))
        await step?.value
        #expect(!playing.navigation.isTraveling && !playing.navigation.hasCome)
        // Nobody left: its tab shows and says that it loads.
        #expect(playing.window.tabs.shown == "/w/a.ts")
        let (back, forward) = (playing.navigation.history.back, playing.navigation.history.forward)
        answer(playing)
        let text = try await playing.window.text(of: "/w/a.ts")
        try await Task.sleep(for: .milliseconds(50))
        #expect(text.focused == 0 && playing.typed.keys.isEmpty)
        #expect(playing.navigation.history.back == back && playing.navigation.history.forward == forward)
    }

    @Test("the text of a tab that is clicked gets the keyboard, and what is typed until it is read")
    func slowTab() async throws {
        let playing = try await start()
        defer { playing.window.stop() }
        let text = try await playing.window.text(of: "/w/b.ts")
        text.panes.first?.focus()
        playing.window.tabs.openFile("/w/a.ts", pin: true)
        #expect(playing.early.hold("x"))
        await reading(playing)
        #expect(playing.early.hold("y") && playing.typed.keys.isEmpty)
        text.keyboardGoesAway()
        answer(playing)
        #expect(await eventually { playing.typed.keys == ["x", "y"] })
        let slow = try await playing.window.text(of: "/w/a.ts")
        #expect(slow.panes.first?.hasKeyboard == true)
        playing.window.tabs.activate("/w/c.ts", in: 0)
        #expect(playing.window.texts.hasKeyboardInShown && !playing.early.hold("z"))
    }

    @Test("keys that type, move or change the text wait; Close Tab, Quit and other commands do not")
    func commands() throws {
        let isForText = { (keys: String) throws -> Bool in
            let binding = try #require(Keybinding(keys: keys))
            return KeyRouter([:]).isForText(PressedKey(typed: binding.letter ?? "", binding))
        }
        for keys in ["A", "Shift+A", "Enter", "Cmd+Enter", "Backspace", "Cmd+Backspace", "Down", "Cmd+Left", "Tab"] {
            #expect(try isForText(keys), "\(keys)")
        }
        for keys in ["Cmd+V", "Cmd+X", "Cmd+C", "Cmd+Z", "Cmd+Shift+Z", "Cmd+A", "Cmd+S", "Cmd+F", "Cmd+/"] {
            #expect(try isForText(keys), "\(keys)")
        }
        for keys in ["Cmd+Q", "Cmd+W", "Cmd+H", "Cmd+M", "Cmd+P", "Cmd+Shift+P", "Ctrl+-", "Cmd+B"] {
            #expect(try !isForText(keys), "\(keys)")
        }
    }
}
