import Testing

@testable import NibtreeKit

/// Replace in Files on a core that the test plays. What it writes to a real disk is in `RealReplaceTests`.
@Suite("Replace in Files", .serialized)
@MainActor
struct ReplaceInFilesTests {
    /// The Text tab with two matches in a.ts, of which a count finds as many.
    private func start() async throws -> (TextsPlayer, WindowPopups, SearchEverywhere) {
        let window = try await TextsPlayer()
        window.player.search.texts.counted = Samples.outcome(("a.ts", 2), preview: true)
        window.player.search.texts.written = Samples.outcome(("a.ts", 2))
        let popups = WindowPopups(texts: window.texts)
        popups.openSearch(.text, isReplaceOpen: true)
        guard case .searchEverywhere(let popup)? = popups.current else {
            throw SceneProblem("Search Everywhere is not open")
        }
        popup.query = "cart"
        popup.replacement = "basket"
        try #require(await eventually { window.player.search.texts.searches.count == 1 })
        try window.player.send(
            Samples.batch([Samples.found("a.ts", 1, 2)], done: true), to: window.player.search.texts.searches[0])
        try #require(await eventually { popup.canReplace })
        return (window, popups, popup)
    }

    private func replaces(_ window: TextsPlayer) -> [JSONValue] { window.player.search.texts.replaces }

    @Test("counts, asks, and writes what was counted, whatever is typed meanwhile")
    func writes() async throws {
        let (window, _, popup) = try await start()
        defer { window.stop() }
        popup.replace(in: .everyFile)
        #expect(popup.status == "Counting matches..." && popup.isReplacing)
        let question = await window.window.question()
        #expect(window.window.message(of: question)?.hasPrefix("Replace 2 matches in 1 file?") == true)
        #expect(!popup.isReplacing)
        popup.replacement = "other"
        popup.query = "carts"
        window.window.answer(question, true)
        #expect(await eventually { window.notes == ["Replaced 2 matches in 1 file"] })
        let sent = replaces(window)
        #expect(sent.count == 2)
        #expect(sent.map { $0["preview"] } == [.bool(true), .bool(false)])
        for name in ["query", "options", "replacement", "filePaths", "skipPaths"] {
            #expect(sent[0][name] == sent[1][name])
        }
        #expect(sent[1]["query"] == .string("cart") && sent[1]["replacement"] == .string("basket"))
        #expect(sent[1]["filePaths"] == .null)
        let ids = window.player.search.texts.replaceIds
        #expect(ids[0] < ids[1])
        // It searches again, and the keyboard goes to the Replace field.
        #expect(await eventually { window.player.search.texts.searches.count == 3 })
        #expect(popup.replaceTurn == 1)
    }

    @Test("a file's own button sends that file alone, and No writes nothing")
    func oneFile() async throws {
        let (window, _, popup) = try await start()
        defer { window.stop() }
        popup.replace(in: .files(["/w/a.ts"]))
        await window.answer(false)
        #expect(await eventually { popup.replaceTurn == 1 })
        #expect(replaces(window).map { $0["filePaths"] } == [.array([.string("/w/a.ts")])])
        #expect(replaces(window)[0]["preview"] == .bool(true))
        #expect(window.notes.isEmpty)
    }

    @Test("files with unsaved edits are named to the core, also ones edited while the question was open")
    func unsaved() async throws {
        let (window, popups, popup) = try await start()
        defer { window.stop() }
        let text = try await window.open("a.ts")
        let other = try await window.open("b.ts")
        text.type("1")
        let own = popups.replace.unsavedPaths
        popups.replace.unsavedPaths = { own() + ["/other window.ts"] }
        popup.replace(in: .everyFile)
        let question = await window.window.question()
        other.type("2")
        window.window.answer(question, true)
        #expect(await eventually { replaces(window).count == 2 })
        let skipped = replaces(window).map { Set($0["skipPaths"]?.texts ?? []) }
        #expect(skipped[0] == ["/w/a.ts", "/other window.ts"])
        #expect(skipped[1] == ["/w/a.ts", "/w/b.ts", "/other window.ts"])
    }

    @Test("a file that is being saved counts as unsaved until that has ended")
    func saving() async throws {
        let (window, _, _) = try await start()
        defer { window.stop() }
        let text = try await window.open("a.ts")
        window.player.holdsAlso = ["write_worktree_file"]
        text.type("1")
        let saving = Task { await window.texts.save() }
        try #require(await eventually { window.player.held.count == 1 })
        // As if the edits were taken back meanwhile.
        text.undo()
        #expect(window.texts.unsavedPaths == ["/w/a.ts"])
        text.type("1")
        window.player.answer(window.player.held[0])
        await saving.value
        #expect(window.texts.unsavedPaths.isEmpty)
    }

    @Test("Stop during the count drops it")
    func stopsCount() async throws {
        let (window, _, popup) = try await start()
        defer { window.stop() }
        window.player.holdsAlso = ["replace_in_files"]
        popup.replace(in: .everyFile)
        try #require(await eventually { window.player.held.count == 1 })
        popup.replace(in: .everyFile)
        #expect(!popup.isReplacing)
        #expect(await eventually { window.player.search.texts.replaceCancels.count == 1 })
        window.player.answer(window.player.held[0])
        #expect(window.player.search.texts.replaceIds[0] < window.player.search.texts.replaceCancels[0])
        try await Task.sleep(for: .milliseconds(100))
        #expect(window.window.dialogs.active == nil && window.notes.isEmpty)
    }

    @Test("closing the popup leaves a write alone, whose end is told and reaches the next popup")
    func closesWhileWriting() async throws {
        let (window, popups, popup) = try await start()
        defer { window.stop() }
        popup.replace(in: .everyFile)
        let question = await window.window.question()
        window.player.holdsAlso = ["replace_in_files"]
        window.window.answer(question, true)
        try #require(await eventually { window.player.held.count == 1 })
        #expect(popup.status == "Replacing...")
        popups.close()
        popups.openSearch(.text)
        guard case .searchEverywhere(let next)? = popups.current else {
            Issue.record("Search Everywhere is not open")
            return
        }
        #expect(next.isReplacing)
        // Stop: it goes on until the core says how far it came.
        next.replace(in: .everyFile)
        #expect(await eventually { window.player.search.texts.replaceCancels.count == 1 })
        #expect(next.isReplacing)
        window.player.search.texts.written.cancelled = true
        window.player.answer(window.player.held[0])
        #expect(await eventually { window.notes == ["Stopped after replacing 2 matches in 1 file"] })
        #expect(!next.isReplacing)
    }

    @Test("closing the popup ends a count, and a question that is still open writes nothing")
    func closesBefore() async throws {
        let (window, popups, popup) = try await start()
        defer { window.stop() }
        popup.replace(in: .everyFile)
        let question = await window.window.question()
        popups.close()
        window.window.answer(question, true)
        try await Task.sleep(for: .milliseconds(100))
        #expect(replaces(window).count == 1 && window.notes.isEmpty)
        popups.openSearch(.text)
        window.player.holdsAlso = ["replace_in_files"]
        popups.replace.press(
            ReplaceInFiles.Order(
                query: "cart", options: TextSearchOptions(), replacement: "", target: .everyFile))
        try #require(await eventually { window.player.held.count == 1 })
        popups.close()
        #expect(popups.replace.phase == nil)
        #expect(await eventually { window.player.search.texts.replaceCancels.count == 1 })
    }

    @Test("a write without an answer says that it failed, and searches again")
    func fails() async throws {
        let (window, _, popup) = try await start()
        defer { window.stop() }
        popup.replace(in: .everyFile)
        let question = await window.window.question()
        window.player.search.texts.replaceFailure = "The core ended"
        window.window.answer(question, true)
        #expect(await eventually { window.notes == ["Replace failed"] })
        #expect(window.player.notes.first?.detail == "The core ended")
        #expect(await eventually { window.player.search.texts.searches.count == 2 })
        #expect(!popup.isReplacing)
    }

    @Test("nothing to replace is told, with the reason")
    func nothing() async throws {
        let (window, _, popup) = try await start()
        defer { window.stop() }
        var count = ReplaceOutcome()
        count.skipped = [
            ReplaceSkippedFile(path: "/w/a.ts", relativePath: "a.ts", reason: .unsaved, matches: 2)
        ]
        window.player.search.texts.counted = count
        popup.replace(in: .everyFile)
        #expect(await eventually { window.notes == ["Nothing to replace"] })
        #expect(window.player.notes.first?.detail == "Skipped 1 file with unsaved changes: a.ts.")
        #expect(window.window.dialogs.active == nil)
    }
}
