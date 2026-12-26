import Testing

@testable import NibtreeKit

/// Texts that are kept unsaved: when their window or folder goes, and when they come back.
@MainActor
@Suite("Unsaved texts", .timeLimit(.minutes(2)))
struct UnsavedTextsTests {
    /// A text of a.ts that was kept while the file had the two lines it still has.
    private let kept = KeptText(workspaceId: "/w", text: "kept", base: EditorLines.mark(of: "one\ntwo\n"))

    @Test("an edit is kept a moment later, and forgotten when it is saved or taken back")
    func keeps() async throws {
        let window = try await TextsPlayer()
        defer { window.stop() }
        let text = try await window.open("a.ts")
        text.type("1")
        #expect(await eventually { window.player.keptTexts["/w/a.ts"]?.text == "one\ntwo\n1" })
        #expect(window.player.keptTexts["/w/a.ts"]?.workspaceId == "/w")
        await window.texts.save()
        #expect(await eventually { window.player.keptTexts.isEmpty })
        text.type("2")
        #expect(await eventually { window.player.keptTexts.count == 1 })
        text.undo()
        #expect(await eventually { window.player.keptTexts.isEmpty })
    }

    @Test("an old write never brings back a text that was saved")
    func order() async throws {
        let window = try await TextsPlayer()
        defer { window.stop() }
        let text = try await window.open("a.ts")
        window.player.holdsAlso = ["unsaved_write"]
        text.type("1")
        #expect(await eventually { !window.player.held.isEmpty })
        await window.texts.save()
        try await Task.sleep(for: .milliseconds(50))
        #expect(!window.player.commands.contains("unsaved_remove"))
        window.player.holdsAlso = []
        window.player.answer(window.player.held.removeFirst())
        await window.texts.unsaved.flush()
        #expect(window.player.keptTexts.isEmpty)
        #expect(window.player.commands.last { $0.hasPrefix("unsaved_") } == "unsaved_remove")
    }

    @Test("closing the folder keeps everything without a question, and it comes back unsaved")
    func comesBack() async throws {
        let window = try await TextsPlayer()
        defer { window.stop() }
        try await window.open("a.ts").type("1")
        try await window.open("b.ts")
        let untitled = try #require(window.tabs.newUntitled())
        try await window.text(of: untitled).type("Shopping list\nmilk")
        #expect(window.texts.unsaved.titles[untitled] == "Shopping list")
        #expect(await window.player.store.leaveWorkspace())
        #expect(window.window.dialogs.active == nil)
        #expect(window.player.keptTexts.count == 2)
        #expect(window.tabs.all.isEmpty)

        await window.window.open(["/w"])
        #expect(window.tabs.all.map(\.path) == ["/w/a.ts", "/w/b.ts", untitled])
        #expect(window.tabs.all.map(\.isDirty) == [true, false, true])
        let notes = try await window.text(of: untitled)
        #expect(notes.text == "Shopping list\nmilk")
        #expect(notes.focused == 1)
        window.tabs.activate("/w/a.ts", in: 0)
        let text = try await window.text(of: "/w/a.ts")
        #expect(text.text == "one\ntwo\n1")
        #expect(window.onDisk("a.ts") == "one\ntwo\n")
        // It is still on disk until it is saved.
        #expect(window.player.keptTexts.count == 2)
    }

    @Test("Save All reaches a kept text whose tab did not show yet")
    func savesHidden() async throws {
        let window = try await TextsPlayer([])
        defer { window.stop() }
        window.player.keptTexts["/w/a.ts"] = kept
        window.window.save(["/w/a.ts", "/w/b.ts"], active: "/w/b.ts", for: "/w")
        await window.window.open(["/w"])
        #expect(window.window.names == ["a!", "b"])
        await window.texts.saveAll()
        #expect(window.onDisk("a.ts") == "kept")
        #expect(window.window.names == ["a", "b"])
        #expect(await eventually { window.player.keptTexts.isEmpty })
    }

    @Test("without reopened tabs only kept texts come back, and the saved tabs stay saved")
    func onlyKept() async throws {
        let window = try await TextsPlayer([]) { $0.set(Preferences.reopenTabsOnStart, to: false) }
        defer { window.stop() }
        window.player.keptTexts["/w/a.ts"] = kept
        window.player.keptTexts["untitled:other1"] = KeptText(workspaceId: "/elsewhere", text: "not here")
        window.window.save(["/w/a.ts", "/w/b.ts"], for: "/w")
        await window.window.open(["/w"])
        #expect(window.window.names == ["a!"])
        window.tabs.saveNow()
        #expect(window.window.savedPaths("/w") == ["/w/a.ts", "/w/b.ts"])
    }

    @Test("the text of a file that is gone goes to an Untitled tab, and one that changed is unsaved against it")
    func otherDisk() async throws {
        let window = try await TextsPlayer([])
        defer { window.stop() }
        window.player.keptTexts["/w/gone.ts"] = KeptText(workspaceId: "/w", text: "lost?")
        window.player.keptTexts["/w/a.ts"] = KeptText(workspaceId: "/w", text: "mine")
        window.player.write("theirs", to: "/w/a.ts")
        await window.window.open(["/w"])
        let untitled = try #require(window.tabs.all.map(\.path).first { !TabKind.isFile($0) })
        #expect(window.tabs.all.count == 2)
        #expect(await eventually { window.player.keptTexts["/w/gone.ts"] == nil })
        window.tabs.activate(untitled, in: 0)
        #expect(try await window.text(of: untitled).text == "lost?")
        window.tabs.activate("/w/a.ts", in: 0)
        #expect(try await window.text(of: "/w/a.ts").text == "mine")
        let file = try window.file("a.ts")
        #expect(file.isDirty)
        // It was typed on another text than the one that is there now.
        #expect(file.outside == .changed)
    }

    @Test("with the setting off leaving asks, and a no keeps everything as it is")
    func asks() async throws {
        let window = try await TextsPlayer { $0.set(Preferences.rememberUnsaved, to: false) }
        defer { window.stop() }
        try await window.open("a.ts").type("1")
        #expect(window.texts.asksBeforeLeaving)
        async let stays = window.player.store.leaveWorkspace()
        #expect(await window.answer(false) == "a.ts has unsaved changes. Close the folder and discard them?")
        #expect(await !stays)
        #expect(window.window.names == ["a!"])
        async let opens = window.player.store.open(folderPath: "/v")
        await window.answer(false)
        #expect(await !opens)
        #expect(window.window.names == ["a!"])
        async let goes = window.texts.mayLeave("Close the window")
        #expect(await window.answer(true) == "a.ts has unsaved changes. Close the window and discard them?")
        #expect(await goes)
        window.player.store.closeWorkspace()
        await window.texts.unsaved.flush()
        #expect(window.player.keptTexts.isEmpty)
    }

    @Test("a text that cannot be kept is asked about, and said once")
    func fullDisk() async throws {
        let window = try await TextsPlayer()
        defer { window.stop() }
        window.player.keepFailure = "No space left on device (os error 28)"
        let text = try await window.open("a.ts")
        text.type("1")
        #expect(await eventually { window.notes == ["Could not keep unsaved changes"] })
        text.type("2")
        async let leaves = window.texts.mayLeave("Close the window")
        #expect(await window.answer(false)?.hasPrefix("a.ts has unsaved changes") == true)
        #expect(await !leaves)
        #expect(window.notes.count == 1)
        window.player.keepFailure = nil
        #expect(await window.texts.mayLeave("Close the window"))
        #expect(window.player.keptTexts["/w/a.ts"]?.text == "one\ntwo\n12")
    }

    /// A busy Mac was as slow as this disk once, and a test that expected no question waited for its answer forever.
    @Test("a disk that is slower than leaving waits is asked about, and giving up ends the question")
    func slowDisk() async throws {
        let window = try await TextsPlayer()
        defer { window.stop() }
        window.texts.keepLimit = .milliseconds(50)
        try await window.open("a.ts").type("1")
        window.player.holdsAlso = ["unsaved_write"]
        let leaving = Task { await window.texts.mayLeave("Close the window") }
        #expect(await window.window.question() != nil)
        leaving.cancel()
        #expect(await leaving.value == false)
        #expect(window.window.names == ["a!"])
        window.player.holdsAlso = []
        window.player.held.forEach { window.player.answer($0) }
        await window.texts.unsaved.flush()
        #expect(window.player.keptTexts["/w/a.ts"]?.text == "one\ntwo\n1")
    }

    @Test("leaving during a save waits for it, but not forever")
    func duringSave() async throws {
        let window = try await TextsPlayer()
        defer { window.stop() }
        let text = try await window.open("a.ts")
        let file = try window.file("a.ts")
        text.type("1")
        window.player.holdsAlso = ["write_worktree_file"]
        async let saved = file.save(isQuiet: true)
        #expect(await eventually { !window.player.held.isEmpty })
        #expect(window.texts.mustFinish)
        #expect(await window.texts.mayLeave("Close the window"))
        #expect(window.player.keptTexts["/w/a.ts"]?.text == "one\ntwo\n1")
        window.player.holdsAlso = []
        window.player.answer(window.player.held.removeFirst())
        #expect(await saved)
        await window.texts.unsaved.flush()
        #expect(!window.texts.mustFinish)
    }

    @Test("a folder more is another workspace, which the Untitled texts belong to then")
    func renamedWorkspace() async throws {
        let window = try await TextsPlayer()
        defer { window.stop() }
        let untitled = try #require(window.tabs.newUntitled())
        try await window.text(of: untitled).type("Notes")
        #expect(await eventually { window.player.keptTexts[untitled]?.workspaceId == "/w" })
        await window.player.store.addFolder(folderPath: "/v")
        #expect(await eventually { window.player.keptTexts[untitled]?.workspaceId == "/w\n/v" })
        #expect(window.player.keptTexts[untitled]?.text == "Notes")
    }
}
