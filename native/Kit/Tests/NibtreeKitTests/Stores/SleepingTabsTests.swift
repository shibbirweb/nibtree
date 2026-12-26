import Testing

@testable import NibtreeKit

/// Unload hidden tabs, with the texts behind them.
@MainActor
@Suite("Sleeping tabs", .timeLimit(.minutes(2)))
struct SleepingTabsTests {
    /// Looks at the tabs now and once more after so many minutes.
    private func pass(_ minutes: Int, _ window: TextsPlayer) {
        window.texts.sleepHiddenTabs(at: .now)
        window.texts.sleepHiddenTabs(at: .now + .seconds(60 * minutes))
    }

    private func isAwake(_ name: String, _ window: TextsPlayer) -> Bool {
        window.texts.file(at: "/w/\(name)") != nil
    }

    @Test("a hidden file gives its text back, and comes back at its place with what is on disk then")
    func sleeps() async throws {
        let window = try await TextsPlayer()
        defer { window.stop() }
        weak var gone: PlainText?
        do {
            let text = try await window.open("a.ts")
            (text.caret, text.topLine) = (5, 1.5)
            gone = text
        }
        try await window.open("b.ts")
        pass(14, window)
        #expect(isAwake("a.ts", window))
        window.texts.sleepHiddenTabs(at: .now + .seconds(16 * 60))
        #expect(!isAwake("a.ts", window))
        #expect(isAwake("b.ts", window))
        #expect(await eventually { gone == nil })
        #expect(window.window.names == ["a", "b"])
        window.player.write("one\ntwo\nnew\n", to: "/w/a.ts")
        window.tabs.activate("/w/a.ts", in: 0)
        let again = try await window.text(of: "/w/a.ts")
        #expect(again.text == "one\ntwo\nnew\n")
        #expect(again.caret == 5 && again.topLine == 1.5)
    }

    @Test("one with edits never sleeps, nor one that a group shows, nor an Untitled text")
    func stays() async throws {
        let window = try await TextsPlayer()
        defer { window.stop() }
        try await window.open("a.ts").type("mine")
        let untitled = try #require(window.tabs.newUntitled())
        try await window.text(of: untitled).type("words")
        try await window.open("b.ts")
        window.tabs.split("/w/b.ts", .right)
        window.tabs.activate("/w/a.ts", in: 0)
        window.tabs.activate("/w/b.ts", in: 1)
        window.tabs.activate("/w/a.ts", in: 0)
        window.tabs.openFile("/w/c.ts", pin: true)
        #expect(window.window.strips[1] == "b")
        pass(100, window)
        #expect(isAwake("a.ts", window))
        #expect(isAwake("b.ts", window))
        #expect(window.texts.untitled(at: untitled)?.editor.text != nil)
    }

    @Test("one that is being saved stays until that ended, and nothing sleeps while the setting is off")
    func busy() async throws {
        let window = try await TextsPlayer()
        defer { window.stop() }
        try await window.open("a.ts").type("1")
        let file = try window.file("a.ts")
        window.player.holdsAlso = ["write_worktree_file"]
        async let saved = file.save(isQuiet: true)
        #expect(await eventually { !window.player.held.isEmpty })
        #expect(!file.canSleep)
        window.player.holdsAlso = []
        window.player.answer(window.player.held.removeFirst())
        #expect(await saved)
        #expect(await eventually { file.canSleep })
        try await window.open("b.ts")
        window.window.settings.set(Preferences.unloadHiddenTabs, to: false)
        pass(100, window)
        #expect(isAwake("a.ts", window))
        window.window.settings.set(Preferences.unloadHiddenTabs, to: true)
        window.window.settings.set(Preferences.unloadHiddenTabsMinutes, to: 5)
        pass(5, window)
        #expect(!isAwake("a.ts", window))
    }

    @Test("a sleeping file closes, moves and is saved with the session as any other")
    func whileAsleep() async throws {
        let window = try await TextsPlayer()
        defer { window.stop() }
        try await window.open("a.ts").caret = 5
        try await window.open("b.ts")
        pass(20, window)
        #expect(!isAwake("a.ts", window))
        window.tabs.saveNow()
        let saved = window.window.settings.state.openTabs["/w"]?.groups[0].tabs[0]
        #expect(saved?.position?.line == 1)
        window.tabs.split("/w/a.ts", .right)
        #expect(try await window.text(of: "/w/a.ts").caret == 5)
        await window.tabs.close(["/w/a.ts"])
        #expect(window.window.strips == ["b"])
    }
}
