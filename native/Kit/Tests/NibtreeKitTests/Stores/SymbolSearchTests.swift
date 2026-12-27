import Testing

@testable import NibtreeKit

/// Classes and symbols in the popups, on a core that the test plays.
@Suite("Symbols in the popups", .serialized)
@MainActor
struct SymbolSearchTests {
    private func start(retry: Duration = .milliseconds(20)) async throws -> (window: TextsPlayer, sources: PopupSources) {
        let window = try await TextsPlayer()
        return (window, PopupSources(texts: window.texts, retryDelay: retry))
    }

    private func search(_ tab: SearchTab, _ query: String, _ sources: PopupSources) -> SearchEverywhere {
        SearchEverywhere(query, tab: tab, isEverywhere: false, recent: [], sources: sources)
    }

    @Test("the index is made when a tab needs it, once, and each tab asks for its own")
    func tabs() async throws {
        let (window, sources) = try await start()
        defer { window.stop() }
        let popup = search(.files, "ad", sources)
        #expect(await eventually { sources.files.answered == "ad" })
        #expect(window.player.search.symbols.opened == 0)
        popup.switchTo(.symbols)
        #expect(await eventually { popup.rows.map(\.id).count == 2 })
        #expect(popup.status == "2 symbols")
        popup.query = "Cart"
        popup.switchTo(.classes)
        #expect(await eventually { popup.rows.map(\.id) == ["c:/w/src/cart.ts:1:3:Cart"] })
        #expect(window.player.search.symbols.asked.last == "classes Cart")
        #expect(window.player.search.symbols.opened == 1)
        #expect(popup.pick(popup.rows[0])?.place == TextPlace(line: 1, column: 3))
        popup.query = "nothing"
        #expect(await eventually { popup.emptyText == "No classes match" })
        popup.query = ""
        #expect(popup.rows.isEmpty && popup.emptyText == "Type a class, interface or type name")
    }

    @Test("All asks for files, classes and the others, and a slow one holds nobody up")
    func all() async throws {
        let (window, sources) = try await start()
        defer { window.stop() }
        window.player.holdsAlso = ["file_search_query"]
        let popup = search(.all, "a", sources)
        #expect(await eventually { popup.rows.map(\.id).contains("c:/w/src/cart.ts:1:3:Cart") })
        #expect(await eventually { popup.rows.first == .header("Classes") && popup.rows.count == 5 })
        #expect(await eventually { !window.player.held.isEmpty })
        window.player.answer(window.player.held[0])
        #expect(await eventually { popup.rows.first == .header("Files") })
        #expect(Set(window.player.search.symbols.asked) == ["classes a", "members a"])
    }

    @Test("typed fast, one question follows the other and the last one counts")
    func latest() async throws {
        let (window, sources) = try await start()
        defer { window.stop() }
        window.player.holdsAlso = ["symbol_search_query"]
        let popup = search(.symbols, "C", sources)
        try #require(await eventually { window.player.held.count == 1 })
        popup.query = "Ca"
        popup.query = "add"
        try await Task.sleep(for: .milliseconds(50))
        #expect(window.player.held.count == 1)
        window.player.holdsAlso = []
        window.player.answer(window.player.held[0])
        #expect(await eventually { popup.rows.count == 2 })
        #expect(window.player.search.symbols.asked == ["all C", "all add"])
    }

    @Test("asks again while the index grows and on its news, and never after closing")
    func grows() async throws {
        let (window, sources) = try await start()
        defer { window.stop() }
        window.player.search.symbols.progress = SymbolSearchProgress(files: 2, symbols: 0, done: false, truncated: false)
        window.player.search.symbols.items = []
        let popup = search(.symbols, "add", sources)
        #expect(await eventually { window.player.search.symbols.asked.count > 2 })
        #expect(popup.status == "Indexing symbols in 2 files..." && popup.emptyText == "Indexing...")
        window.player.search.symbols.items = [Samples.symbol("add", .method, line: 4)]
        try window.player.tell(SymbolSearchProgress(files: 6, symbols: 1, done: true, truncated: false))
        #expect(await eventually { popup.rows.count == 1 && popup.status == "1 symbol" })
        sources.close()
        try await Task.sleep(for: .milliseconds(60))
        let count = window.player.search.symbols.asked.count
        try window.player.tell(SymbolSearchProgress(files: 7, symbols: 1, done: true, truncated: false))
        try await Task.sleep(for: .milliseconds(100))
        #expect(window.player.search.symbols.asked.count == count)
        #expect(window.player.search.calls == ["open", "close"])
    }

    @Test("# in Quick Open finds symbols of the workspace, and picks open their file there")
    func workspaceSymbols() async throws {
        let (window, _) = try await start()
        defer { window.stop() }
        let popups = WindowPopups(texts: window.texts)
        popups.openQuickOpen("#")
        guard case .quickOpen(let popup)? = popups.current else {
            Issue.record("Quick Open is not open")
            return
        }
        #expect(popup.list.emptyText == "Type a class, function or constant name")
        #expect(popup.status == "Go to Symbol in Workspace")
        popup.typed = "#addAll"
        #expect(await eventually { popup.list.entries.count == 1 })
        let id = try #require(popup.list.entries.first?.id)
        #expect(popup.pick(id) == .file("/w/src/cart.ts", at: TextPlace(line: 9, column: 3)))
        popup.typed = "#nothing"
        #expect(await eventually { popup.list.emptyText == "No symbols match" })
        popups.close()
    }

    @Test("@ reads the text with what is not saved, once, and goes to a line of it")
    func outline() async throws {
        let (window, _) = try await start()
        defer { window.stop() }
        window.player.search.symbols.outline = OutlineResult(items: [
            OutlineItem(name: "one", kind: .function, container: nil, line: 1, column: 1, depth: 0),
            OutlineItem(name: "two", kind: .function, container: nil, line: 2, column: 2, depth: 0),
        ])
        let popups = WindowPopups(texts: window.texts)
        try await window.open("a.ts").type("typed")
        popups.openQuickOpen("@")
        guard case .quickOpen(let popup)? = popups.current else {
            Issue.record("Quick Open is not open")
            return
        }
        #expect(await eventually { popup.list.entries.count == 2 })
        popup.typed = "@two"
        #expect(popup.list.entries.map(\.id) == ["2:2:two"])
        #expect(popup.pick("2:2:two") == .place(TextPlace(line: 2, column: 2)))
        #expect(window.player.search.symbols.outlined == ["one\ntwo\ntyped"])
        popups.close()
    }
}
