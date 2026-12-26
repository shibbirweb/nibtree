import Testing

@testable import NibtreeKit

/// Kept texts whose file changed while no window was open, and ones that cannot be read.
@MainActor
@Suite("Kept texts", .timeLimit(.minutes(2)))
struct KeptTextsTests {
    private let mark = EditorLines.mark(of: "one\ntwo\n")

    /// "/w" with a kept text of a.ts, which was edited from its two lines.
    private func reopened(
        _ settings: (SettingsStore) -> Void = { _ in }, _ change: (StorePlayer) -> Void
    ) async throws -> TextsPlayer {
        let window = try await TextsPlayer([], settings: settings)
        window.player.keptTexts["/w/a.ts"] = KeptText(workspaceId: "/w", text: "mine", base: mark)
        change(window.player)
        await window.window.open(["/w"])
        return window
    }

    @Test("a file that changed since asks before a save, also after one more restart")
    func changedSince() async throws {
        let window = try await reopened { $0.write("pulled", to: "/w/a.ts") }
        defer { window.stop() }
        try await window.text(of: "/w/a.ts").type("!")
        #expect(try window.file("a.ts").outside == .changed)
        #expect(await window.player.store.leaveWorkspace())
        #expect(window.player.keptTexts["/w/a.ts"] == KeptText(workspaceId: "/w", text: "mine!", base: mark))
        await window.window.open(["/w"])
        let text = try await window.text(of: "/w/a.ts")
        let file = try window.file("a.ts")
        #expect(text.text == "mine!" && file.outside == .changed)
        // A look at the disk that finds nothing new changes nothing of that.
        try window.touch()
        try await Task.sleep(for: .milliseconds(100))
        #expect(file.outside == .changed)
        async let kept = file.save()
        #expect(await window.answer(false)?.contains("was changed outside Nibtree") == true)
        #expect(await !kept)
        #expect(window.onDisk("a.ts") == "pulled")
        async let written = file.save()
        await window.answer(true)
        #expect(await written)
        #expect(window.onDisk("a.ts") == "mine!")
        #expect(file.outside == nil)
        text.type("?")
        #expect(await file.save(isQuiet: true))
    }

    @Test("auto save leaves such a file alone")
    func noAutoSave() async throws {
        let window = try await reopened({ $0.set(Preferences.autoSave, to: .onFocusChange) }) {
            $0.write("pulled", to: "/w/a.ts")
        }
        defer { window.stop() }
        try await window.text(of: "/w/a.ts").type("!")
        window.texts.windowLeft()
        try await Task.sleep(for: .milliseconds(100))
        #expect(window.onDisk("a.ts") == "pulled")
        #expect(window.window.dialogs.active == nil)
    }

    @Test("a file that was only written again, or has the kept text already, is no conflict")
    func noFalseAlarm() async throws {
        let same = try await reopened { $0.write("one\ntwo\n", to: "/w/a.ts") }
        defer { same.stop() }
        _ = try await same.text(of: "/w/a.ts")
        let file = try same.file("a.ts")
        #expect(file.outside == nil && file.isDirty)
        #expect(await file.save(isQuiet: true))
        #expect(same.onDisk("a.ts") == "mine")

        let done = try await reopened { $0.write("mine", to: "/w/a.ts") }
        defer { done.stop() }
        _ = try await done.text(of: "/w/a.ts")
        #expect(try !done.file("a.ts").isDirty)
        #expect(try done.file("a.ts").outside == nil)
        #expect(await eventually { done.player.keptTexts.isEmpty })
    }

    @Test("a file that gets the old text back is no conflict anymore, and Revert takes the new one")
    func resolved() async throws {
        let back = try await reopened { $0.write("pulled", to: "/w/a.ts") }
        defer { back.stop() }
        let text = try await back.text(of: "/w/a.ts")
        let file = try back.file("a.ts")
        back.player.write("one\ntwo\n", to: "/w/a.ts")
        try back.touch()
        #expect(await eventually { file.outside == nil })
        #expect(text.text == "mine" && file.isDirty)

        let other = try await reopened { $0.write("pulled", to: "/w/a.ts") }
        defer { other.stop() }
        let theirs = try await other.text(of: "/w/a.ts")
        async let reverted: Void = other.texts.revert()
        await other.answer(true)
        await reverted
        #expect(theirs.text == "pulled")
        #expect(try other.file("a.ts").outside == nil)
    }

    @Test("a kept text that cannot be read stays, is told, and comes with another try")
    func unread() async throws {
        let window = try await reopened { $0.keptFailures = ["unsaved_read"] }
        defer { window.stop() }
        let file = try window.file("a.ts")
        #expect(await eventually { file.canRetry })
        #expect(file.problem != nil && file.editor.text == nil && !file.isEditable)
        #expect(window.notes == ["Could not read your unsaved changes to a.ts"])
        #expect(window.window.names == ["a!"])
        await window.texts.saveAll()
        #expect(await window.texts.mayLeave("Close the window"))
        await window.texts.unsaved.flush()
        #expect(window.player.keptTexts["/w/a.ts"]?.text == "mine")
        #expect(window.onDisk("a.ts") == "one\ntwo\n")
        window.player.keptFailures = []
        await file.retry()
        #expect(try await window.text(of: "/w/a.ts").text == "mine")
        #expect(file.problem == nil && !file.canRetry && file.outside == nil)
    }

    @Test("the same for an Untitled text, which goes only when its tab is closed with a yes")
    func unreadUntitled() async throws {
        let window = try await reopened { player in
            player.keptTexts = ["untitled:abc1": KeptText(workspaceId: "/w", text: "Notes")]
            player.keptFailures = ["unsaved_read"]
        }
        defer { window.stop() }
        let untitled = try #require(window.texts.untitled(at: "untitled:abc1"))
        #expect(await eventually { untitled.problem != nil })
        await window.texts.unsaved.flush()
        #expect(window.player.keptTexts.count == 1)
        #expect(window.tabs.all.map(\.isDirty) == [true])
        window.player.keptFailures = []
        await untitled.retry()
        #expect(untitled.editor.text?.text == "Notes")
        #expect(untitled.problem == nil)
        async let closed = window.tabs.close(["untitled:abc1"])
        await window.answer(true)
        #expect(await closed)
        #expect(await eventually { window.player.keptTexts.isEmpty })
    }

    @Test("without the list of kept texts a file still finds its own, and no edit writes over one that is unread")
    func noList() async throws {
        let window = try await reopened { $0.keptFailures = ["unsaved_list"] }
        defer { window.stop() }
        #expect(window.notes == ["Could not look for unsaved changes"])
        let text = try await window.open("a.ts")
        #expect(text.text == "mine")
        #expect(window.window.names == ["a!"])
        #expect(try await window.open("b.ts").text == "one\ntwo\n")
        let untitled = try #require(window.tabs.newUntitled())
        #expect(try await window.text(of: untitled).text.isEmpty)
        #expect(window.player.keptTexts["/w/a.ts"]?.text == "mine")
    }
}
