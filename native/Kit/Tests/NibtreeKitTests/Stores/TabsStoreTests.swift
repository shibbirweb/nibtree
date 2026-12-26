import Testing

@testable import NibtreeKit

/// Opening, closing and moving tabs, over a core the test plays.
@MainActor
@Suite("Tabs store", .timeLimit(.minutes(2)))
struct TabsStoreTests {
    @Test("a click opens in the preview tab, a double click in one that stays, and nothing opens without a folder")
    func opens() async throws {
        let window = try await TabsPlayer([])
        defer { window.stop() }
        window.tabs.openFile("/w/a.ts")
        #expect(window.names == [])
        await window.open(["/w"])
        window.tabs.openFile("/w/a.ts")
        window.tabs.openFile("/w/b.ts")
        #expect(window.names == ["b*"])
        window.tabs.keep("/w/b.ts")
        window.tabs.openFile("/w/c.ts")
        #expect(window.names == ["b", "c*"])
        #expect(window.tabs.shownFile == "/w/c.ts")
        window.tabs.activate("/w/b.ts", in: 0)
        #expect(window.tabs.shown == "/w/b.ts")
        #expect(window.names == ["b", "c*"])
    }

    @Test("the tab limit closes what was used longest ago, only for a new file, and passes over unsaved tabs")
    func limit() async throws {
        let window = try await TabsPlayer()
        defer { window.stop() }
        window.openAll("a", "b", "c", "d")
        window.settings.set(Preferences.tabLimit, to: 3)
        #expect(window.names.count == 4)
        window.tabs.activate("/w/a.ts", in: 0)
        #expect(window.names.count == 4)
        window.tabs.setDirty("/w/b.ts", true)
        window.openAll("e")
        #expect(window.names == ["a", "e", "b!"])
        window.settings.set(Preferences.tabLimit, to: 1)
        window.tabs.openFile("/w/f.ts")
        #expect(window.names == ["f*", "b!"])
        #expect(window.tabs.closedCount == 4)
    }

    @Test("tells who listens of every tab that closed, once")
    func listeners() async throws {
        let window = try await TabsPlayer()
        defer { window.stop() }
        var closed: [String] = []
        window.tabs.onClosed { closed += $0 }
        window.openAll("a", "b", "c")
        await window.tabs.close(["/w/b.ts", "/w/gone.ts"], in: 0)
        #expect(closed == ["/w/b.ts"])
        window.player.store.closeWorkspace()
        #expect(closed == ["/w/b.ts", "/w/a.ts", "/w/c.ts"])
        #expect(window.tabs.shown == nil)
        #expect(window.tabs.closedCount == 0)
    }

    @Test("asks before edits are thrown away, with the names")
    func asks() async throws {
        let window = try await TabsPlayer()
        defer { window.stop() }
        window.openAll("a", "b", "c")
        window.tabs.setDirty("/w/a.ts", true)
        async let kept = window.tabs.close(["/w/a.ts"], in: 0)
        let one = await window.question()
        #expect(one?.title == "Unsaved Changes")
        #expect(window.message(of: one) == "a.ts has unsaved changes. Close it and discard them?")
        window.answer(one, false)
        #expect(await !kept)
        #expect(window.names == ["a!", "b", "c"])
        window.tabs.setDirty("/w/c.ts", true)
        async let all: Void = window.tabs.closeAll(in: 0)
        let two = await window.question()
        #expect(
            window.message(of: two)
                == "2 files have unsaved changes (a.ts, c.ts). Close them and discard the changes?")
        window.answer(two, true)
        await all
        #expect(window.names == [])
    }

    @Test("the same close asked for twice asks once, and closes what is there after the answer")
    func whileAsking() async throws {
        let window = try await TabsPlayer()
        defer { window.stop() }
        window.openAll("a", "b", "c")
        window.tabs.setDirty("/w/a.ts", true)
        async let first = window.tabs.close(["/w/a.ts", "/w/b.ts", "/w/c.ts"])
        let question = await window.question()
        #expect(await !window.tabs.close(["/w/c.ts", "/w/a.ts", "/w/b.ts"]))
        // Meanwhile one closes, one opens, and one gets edits that nobody was asked about.
        await window.tabs.close(["/w/b.ts"])
        window.openAll("d")
        window.tabs.setDirty("/w/c.ts", true)
        window.answer(question, true)
        #expect(await first)
        #expect(window.names.sorted() == ["c!", "d"])
        #expect(window.dialogs.active == nil)
    }

    @Test("an answer after the workspace closed does nothing to the next one")
    func closedMeanwhile() async throws {
        let window = try await TabsPlayer()
        defer { window.stop() }
        window.openAll("a")
        window.tabs.setDirty("/w/a.ts", true)
        async let closing = window.tabs.close(["/w/a.ts"])
        let question = await window.question()
        await window.open(["/w"])
        window.openAll("a")
        window.answer(question, true)
        #expect(await !closing)
        #expect(window.tabs.all.map(\.path) == ["/w/a.ts"])
    }

    @Test("Reopen Closed Tab gives them back at their place, the last first, and passes over files that are gone")
    func reopens() async throws {
        let window = try await TabsPlayer()
        defer { window.stop() }
        window.openAll("a", "b", "c", "d")
        window.tabs.setPinned("/w/a.ts", true)
        for name in ["a", "c", "d"] {
            await window.tabs.close(["/w/\(name).ts"])
        }
        window.player.entries["/w"]?.removeAll { $0.name == "d.ts" }
        #expect(await window.tabs.reopenClosed())
        #expect(window.names == ["b", "c"])
        #expect(window.tabs.shown == "/w/c.ts")
        #expect(await window.tabs.reopenClosed())
        #expect(window.names == ["a^", "b", "c"])
        #expect(await !window.tabs.reopenClosed())
        #expect(window.player.notes.isEmpty)
        window.openAll("d")
        await window.tabs.close(["/w/d.ts"])
        #expect(await !window.tabs.reopenClosed())
        #expect(window.player.notes == [WorkspaceNote(.info, "No closed tab to reopen")])
    }

    @Test("a tab whose file was renamed or deleted elsewhere stays")
    func gone() async throws {
        let window = try await TabsPlayer()
        defer { window.stop() }
        window.openAll("a", "b")
        #expect(await !window.tabs.isGone("/w/a.ts"))
        window.player.entries["/w"]?.removeAll { $0.name == "a.ts" }
        try window.player.entriesChanged("/w")
        #expect(await eventually { window.player.store.listingVersion > 0 })
        #expect(window.names == ["a", "b"])
        #expect(await window.tabs.isGone("/w/a.ts"))
        window.player.cannotLook = true
        #expect(await !window.tabs.isGone("/w/a.ts"))
    }

    @Test("a dragged tab lands at its place in the strip and shows")
    func moves() async throws {
        let window = try await TabsPlayer()
        defer { window.stop() }
        window.openAll("a", "b", "c", "d")
        window.tabs.move(from: 0, to: 2, in: 0)
        #expect(window.names == ["b", "c", "a", "d"])
        #expect(window.tabs.shown == "/w/a.ts")
        window.tabs.move(from: 3, to: 0, in: 0)
        #expect(window.names == ["d", "b", "c", "a"])
        window.tabs.move(from: 9, to: 0, in: 0)
        window.tabs.move(from: 1, to: 1, in: 0)
        #expect(window.names == ["d", "b", "c", "a"])
        #expect(window.tabs.shown == "/w/b.ts")
        window.tabs.step(-1)
        #expect(window.tabs.shown == "/w/d.ts")
        window.tabs.step(-1)
        #expect(window.tabs.shown == "/w/a.ts")
    }

    @Test("a folder taken out closes its tabs, after a question, and leaves the others")
    func folders() async throws {
        let window = try await TabsPlayer(["/w", "/v"])
        defer { window.stop() }
        window.openAll("a")
        window.tabs.openFile("/v/v.ts", pin: true)
        window.tabs.openOther("commit:abcd1234@/v")
        window.tabs.openOther("terminal:1")
        window.tabs.setDirty("/v/v.ts", true)
        async let kept: Void = window.player.store.removeFolder(root: "/v")
        window.answer(await window.question(), false)
        await kept
        #expect(window.player.store.folders.count == 2)
        async let gone: Void = window.player.store.removeFolder(root: "/v")
        window.answer(await window.question(), true)
        await gone
        #expect(window.player.store.folders.map(\.root) == ["/w"])
        #expect(window.tabs.all.map(\.path) == ["/w/a.ts", "terminal:1"])
    }

    @Test("files that are moved keep their tabs, and nothing counts as closed")
    func follows() async throws {
        let window = try await TabsPlayer()
        defer { window.stop() }
        var closed: [String] = []
        window.tabs.onClosed { closed += $0 }
        window.openAll("a", "b")
        window.tabs.follow([WorkspacePaths.Move(from: "/w/b.ts", to: "/w/x/z.ts")])
        #expect(window.names == ["a", "z"])
        #expect(window.tabs.shownFile == "/w/x/z.ts")
        #expect(closed.isEmpty && window.tabs.closedCount == 0)
        window.tabs.close(under: ["/w/x"])
        #expect(window.names == ["a"])
        #expect(closed == ["/w/x/z.ts"])
    }

    @Test("40 tabs with long names: a close and an open change what shows once each")
    func many() async throws {
        let window = try await TabsPlayer()
        defer { window.stop() }
        let long = String(repeating: "lang-é-", count: 30)
        for index in 0..<40 {
            window.tabs.openFile("/w/\(index % 4)/\(long)\(index / 4).ts", pin: true)
        }
        #expect(window.tabs.all.count == 40)
        let labels = window.tabs.groups.focused.labels
        #expect(Set(labels.map { "\($0.hint ?? "") \($0.name)" }).count == 40)
        var shown = 0
        window.tabs.didShow = { _ in shown += 1 }
        await window.tabs.close([window.tabs.all[3].path], in: 0)
        #expect(shown == 0)
        window.tabs.openFile("/w/a.ts")
        #expect(shown == 1)
        await window.tabs.closeShown()
        #expect(shown == 2)
        #expect(window.tabs.all.count == 39)
    }
}
