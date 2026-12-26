import Testing

@testable import NibtreeKit

/// Files that save themselves, Save All, and what the tabs say of the files behind them.
@MainActor
@Suite("Auto save and Save All", .timeLimit(.minutes(2)))
struct AutoSaveStoreTests {
    @Test("saves after a pause, without a word, and leaves the line with the caret alone")
    func afterDelay() async throws {
        let window = try await TextsPlayer { settings in
            settings.set(Preferences.autoSave, to: .afterDelay)
            settings.set(Preferences.autoSaveDelayMs, to: 100)
            settings.set(Preferences.trimTrailingWhitespace, to: true)
        }
        defer { window.stop() }
        let text = try await window.open("a.ts")
        text.type("three  \nfour ")
        #expect(await eventually { window.onDisk("a.ts") == "one\ntwo\nthree\nfour " })
        #expect(await eventually { window.window.names == ["a"] })
        #expect(window.notes.isEmpty)
    }

    @Test("saves when another tab shows or the window is left, but not over a change from outside")
    func onFocusChange() async throws {
        let window = try await TextsPlayer { $0.set(Preferences.autoSave, to: .onFocusChange) }
        defer { window.stop() }
        let text = try await window.open("a.ts")
        text.type("1")
        try await window.open("b.ts")
        #expect(await eventually { window.onDisk("a.ts") == "one\ntwo\n1" })
        window.tabs.activate("/w/a.ts", in: 0)
        text.type("2")
        window.texts.windowLeft()
        #expect(await eventually { window.onDisk("a.ts") == "one\ntwo\n12" })
        #expect(await eventually { window.window.names == ["a", "b"] })
        text.type("3")
        window.player.write("theirs", to: "/w/a.ts")
        window.texts.windowLeft()
        let file = try window.file("a.ts")
        #expect(await eventually { file.outside == .changed && !file.isSaving })
        window.texts.windowLeft()
        try await Task.sleep(for: .milliseconds(100))
        #expect(window.onDisk("a.ts") == "theirs")
        #expect(window.window.dialogs.active == nil)
    }

    @Test("Save All writes every file and says it once, then asks for each Untitled text")
    func saveAll() async throws {
        let window = try await TextsPlayer()
        defer { window.stop() }
        try await window.open("a.ts").type("1")
        try await window.open("b.ts").type("2")
        let untitled = try #require(window.tabs.newUntitled())
        try await window.text(of: untitled).type("Notes")
        await window.texts.saveAll()
        #expect(window.onDisk("a.ts") == "one\ntwo\n1")
        #expect(window.onDisk("b.ts") == "one\ntwo\n2")
        #expect(window.notes == ["Saved 2 files"])
        #expect(window.asked == ["/w Notes.txt"])
        #expect(window.tabs.all.filter(\.isDirty).map(\.path) == [untitled])
    }

    @Test("the core hears which files are open, and nothing when none is")
    func watched() async throws {
        let window = try await TextsPlayer()
        defer { window.stop() }
        try await window.open("b.ts")
        try await window.open("a.ts")
        _ = window.tabs.newUntitled()
        await window.tabs.close(["/w/b.ts"])
        window.player.store.closeWorkspace()
        #expect(await eventually { window.player.openFiles.last == [] })
        #expect(window.player.openFiles == [["/w/b.ts"], ["/w/a.ts", "/w/b.ts"], ["/w/a.ts"], []])
    }

    @Test("an ignored file that grows is read again")
    func ignored() async throws {
        let window = try await TextsPlayer()
        defer { window.stop() }
        window.player.disk["/w/c.log"] = DiskText(text: "1\n")
        let text = try await window.open("c.log")
        window.player.write("1\n2\n", to: "/w/c.log")
        try window.player.send(OpenFilesChangedEvent(filePaths: ["/w/c.log"]), name: OpenFilesChangedEvent.name)
        #expect(await eventually { text.text == "1\n2\n" })
    }

    @Test("the menu knows what can be saved and taken back")
    func menu() async throws {
        let window = try await TextsPlayer()
        defer { window.stop() }
        let state = { () -> MenuState in
            var inputs = MenuInputs()
            inputs.folderCount = 1
            inputs.read(window.tabs)
            inputs.read(window.texts)
            return MenuState(inputs)
        }
        #expect(!state().isEnabled(.fileSave) && !state().isEnabled(.fileRevert))
        let text = try await window.open("a.ts")
        #expect(!state().isEnabled(.fileSave) && state().isEnabled(.fileRevert))
        text.type("1")
        #expect(state().isEnabled(.fileSave) && state().isEnabled(.fileSaveAll))
        window.player.disk["/w/c.ts"] = DiskText(text: "", isBinary: true)
        window.tabs.openFile("/w/c.ts", pin: true)
        #expect(!state().isEnabled(.fileSave) && !state().isEnabled(.fileRevert))
    }

    @Test("the place is kept a moment after it moved, and comes back with the closed tab")
    func places() async throws {
        let window = try await TextsPlayer()
        defer { window.stop() }
        let text = try await window.open("a.ts")
        (text.caret, text.topLine) = (5, 1.5)
        await window.tabs.close(["/w/a.ts"])
        await window.tabs.reopenClosed()
        let again = try await window.text(of: "/w/a.ts")
        #expect(again !== text)
        #expect(again.topLine == 1.5)
    }
}
