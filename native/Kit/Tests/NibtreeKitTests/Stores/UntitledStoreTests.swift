import Testing

@testable import NibtreeKit

/// File > New File, and where its text goes.
@MainActor
@Suite("Untitled texts", .timeLimit(.minutes(2)))
struct UntitledStoreTests {
    private func new(_ window: TextsPlayer, _ words: String) async throws -> (path: String, text: PlainText) {
        let path = try #require(window.tabs.newUntitled())
        let text = try await window.text(of: path)
        text.type(words)
        return (path, text)
    }

    @Test("it is unsaved while it has any text, and closes without a question when it is empty")
    func empty() async throws {
        let window = try await TextsPlayer()
        defer { window.stop() }
        let (path, text) = try await new(window, "a")
        #expect(window.tabs.all.map(\.isDirty) == [true])
        text.undo()
        #expect(window.tabs.all.map(\.isDirty) == [false])
        #expect(await window.tabs.close([path]))
        #expect(window.tabs.closedCount == 0)
        let none = try await TextsPlayer([])
        defer { none.stop() }
        #expect(none.tabs.newUntitled() == nil)
    }

    @Test("a save inside the workspace turns the tab into the file's, a cancelled one does nothing")
    func inside() async throws {
        let window = try await TextsPlayer()
        defer { window.stop() }
        let (path, _) = try await new(window, "Shopping: list\nmilk")
        await window.texts.save()
        #expect(window.asked == ["/w Shopping list.txt"])
        #expect(window.tabs.all.map(\.path) == [path])
        window.place = "/w/notes é.txt"
        await window.texts.save()
        #expect(window.onDisk("notes é.txt") == "Shopping: list\nmilk")
        #expect(window.tabs.all.map(\.path) == ["/w/notes é.txt"])
        #expect(window.notes == ["Saved notes é.txt"])
        #expect(try await window.text(of: "/w/notes é.txt").text == "Shopping: list\nmilk")
        await window.texts.unsaved.flush()
        #expect(window.player.keptTexts.isEmpty)
    }

    @Test("a save outside closes the tab and says where the file is")
    func outside() async throws {
        let window = try await TextsPlayer()
        defer { window.stop() }
        _ = try await new(window, "a")
        window.place = "/elsewhere/a.txt"
        await window.texts.save()
        #expect(window.player.disk["/elsewhere/a.txt"]?.text == "a")
        #expect(window.tabs.all.isEmpty)
        #expect(
            window.player.notes.last?.detail == "/elsewhere/a.txt is outside the workspace, so its tab closed.")
    }

    @Test("what is typed while it is written stays in the tab")
    func typedMeanwhile() async throws {
        let window = try await TextsPlayer()
        defer { window.stop() }
        let (path, text) = try await new(window, "a")
        window.place = "/w/new.txt"
        window.player.holdsAlso = ["write_worktree_file"]
        async let saved: Void = window.texts.save()
        #expect(await eventually { !window.player.held.isEmpty })
        text.type("b")
        window.player.holdsAlso = []
        window.player.answer(window.player.held.removeFirst())
        await saved
        #expect(window.onDisk("new.txt") == "a")
        #expect(window.tabs.all.map(\.path) == [path])
        #expect(text.text == "ab")
    }

    @Test("Revert takes the whole text away after a question, and Close asks with the title")
    func revert() async throws {
        let window = try await TextsPlayer()
        defer { window.stop() }
        let (path, text) = try await new(window, "Notes")
        async let closed = window.tabs.close([path])
        #expect(await window.answer(false) == "Notes has unsaved changes. Close it and discard them?")
        #expect(await !closed)
        async let reverted: Void = window.texts.revert()
        #expect(await window.answer(true) == "Discard the text of Notes?")
        await reverted
        #expect(text.text.isEmpty)
        #expect(window.texts.unsaved.titles[path] == "Untitled")
    }
}
