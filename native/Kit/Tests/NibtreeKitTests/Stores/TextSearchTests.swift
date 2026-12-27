import Testing

@testable import NibtreeKit

/// Find in Files on a core that the test plays.
@Suite("Find in Files", .serialized)
@MainActor
struct TextSearchTests {
    private func start(_ query: String) async throws -> (TextsPlayer, PopupSources, SearchEverywhere) {
        let window = try await TextsPlayer()
        let sources = PopupSources(texts: window.texts)
        return (
            window, sources, SearchEverywhere(query, tab: .text, isEverywhere: false, recent: [], sources: sources)
        )
    }

    private func search(_ number: Int, _ window: TextsPlayer) async throws -> PlayedSearch {
        try #require(await eventually { window.player.search.texts.searches.count >= number })
        return window.player.search.texts.searches[number - 1]
    }

    @Test("rows come while it runs, and stay until the next search has something to say")
    func streams() async throws {
        let (window, _, popup) = try await start("cart")
        defer { window.stop() }
        let first = try await search(1, window)
        #expect(first.query == "cart" && popup.status == "Searching...")
        try window.player.send(Samples.batch([Samples.found("a.ts", 1, 2)]), to: first)
        #expect(await eventually { popup.rows.count == 3 })
        #expect(popup.status == "Searching... 2 matches in 1 file")
        #expect(popup.pick(popup.rows[0]) == nil)
        #expect(popup.pick(popup.rows[2])?.place == TextPlace(line: 2, column: 5))
        popup.selected = popup.rows[2].id
        try window.player.send(Samples.batch([Samples.found("b.ts", 1)], done: true), to: first)
        #expect(await eventually { popup.rows.count == 5 && popup.status == "1 match in 1 file" })
        #expect(popup.selected == popup.rows[2].id)

        popup.query = "carts"
        let second = try await search(2, window)
        #expect(second.searchId > first.searchId)
        #expect(popup.rows.count == 5 && popup.selected == nil)
        // An empty answer is one too.
        try window.player.send(Samples.batch([], done: true), to: second)
        #expect(await eventually { popup.rows.isEmpty && popup.emptyText == "No matches" })
    }

    @Test("what an older search still sends is dropped")
    func older() async throws {
        let (window, _, popup) = try await start("cart")
        defer { window.stop() }
        let first = try await search(1, window)
        popup.setOptions(TextSearchOptions(matchCase: true))
        let second = try await search(2, window)
        #expect(second.options == TextSearchOptions(matchCase: true))
        try window.player.send(Samples.batch([Samples.found("old.ts", 1)], done: true), to: first)
        try window.player.send(Samples.batch([Samples.found("new.ts", 1)], done: true), to: second)
        #expect(await eventually { !popup.rows.isEmpty })
        guard case .textFile(let file) = popup.rows[0] else {
            Issue.record("No file")
            return
        }
        #expect(file.name == "new.ts" && popup.rows.count == 2)
    }

    @Test("a short query, another tab and closing stop it")
    func stops() async throws {
        let (window, sources, popup) = try await start("cart")
        defer { window.stop() }
        let first = try await search(1, window)
        popup.query = "c"
        #expect(await eventually { window.player.search.texts.cancelled.count == 1 })
        #expect(window.player.search.texts.cancelled[0] > first.searchId)
        #expect(popup.emptyText == "Type at least 2 characters to search file contents")
        popup.query = "cart"
        _ = try await search(2, window)
        popup.switchTo(.files)
        #expect(await eventually { window.player.search.texts.cancelled.count == 2 })
        popup.switchTo(.text)
        let third = try await search(3, window)
        sources.close()
        #expect(await eventually { window.player.search.texts.cancelled.count == 3 })
        try window.player.send(Samples.batch([Samples.found("late.ts", 1)], done: true), to: third)
        try await Task.sleep(for: .milliseconds(50))
        #expect(sources.texts.results.rows.isEmpty)
        // One that is over needs no end.
        sources.close()
        #expect(window.player.search.texts.cancelled.count == 3)
    }

    @Test("a bad pattern is a status, and nothing can be replaced")
    func badPattern() async throws {
        let (window, _, popup) = try await start("ca(")
        defer { window.stop() }
        let first = try await search(1, window)
        try window.player.send(Samples.batch([], done: true, error: "Invalid regular expression: x"), to: first)
        #expect(await eventually { popup.hasError })
        #expect(popup.status == "Invalid regular expression: x" && popup.emptyText == popup.status)
        #expect(!popup.canReplace && window.notes.isEmpty)
    }

    @Test("a search that fails says why")
    func fails() async throws {
        let (window, _, popup) = try await start("cart")
        defer { window.stop() }
        let first = try await search(1, window)
        window.player.core.fail(first.call, #"{"kind":"io","message":"Disk gone"}"#)
        #expect(await eventually { popup.status == "Disk gone" && popup.hasError })
    }
}
