import Testing

@testable import NibtreeKit

@Suite("Files a popup looks for", .serialized)
@MainActor
struct FileSearchTests {
    private func start(retry: Duration = .milliseconds(20)) async throws -> (player: StorePlayer, search: FileSearch) {
        let window = try await TabsPlayer()
        return (window.player, FileSearch(workspace: window.player.store, retryDelay: retry))
    }

    private let growing = FileSearchProgress(indexed: 2, done: false, truncated: false)

    @Test("asks in the name of its window, and closes the index after it opened it")
    func order() async throws {
        let (player, search) = try await start()
        defer { player.stop() }
        search.open {}
        search.ask("a")
        #expect(await eventually { search.results.rows.map(\.path) == ["/w/a.ts"] })
        #expect(search.answered == "a" && search.results.matched == 1 && !search.isIndexing)
        search.close()
        #expect(search.results == SourceResults() && search.index == nil)
        // Closed at once, and opened again at once.
        search.open {}
        search.close()
        search.open {}
        #expect(await eventually { player.search.calls.count == 5 })
        #expect(player.search.calls == ["open", "close", "open", "close", "open"])
        #expect(player.search.windows == ["test"])
    }

    @Test("an index that is ready is asked once")
    func once() async throws {
        let (player, search) = try await start()
        defer { player.stop() }
        search.open {}
        search.ask("b")
        #expect(await eventually { !search.results.rows.isEmpty })
        search.ask("b")
        try await Task.sleep(for: .milliseconds(100))
        #expect(player.search.asked == ["b"])
    }

    @Test("asks again while the index grows, and on its news")
    func grows() async throws {
        let (player, search) = try await start()
        defer { player.stop() }
        player.search.progress = growing
        search.open {}
        search.ask("c")
        #expect(await eventually { player.search.asked.count > 2 })
        #expect(search.isIndexing)
        try player.tell(FileSearchProgress(indexed: 6, done: true, truncated: true))
        #expect(await eventually { !search.isIndexing })
        #expect(search.index?.truncated == true)
        try await Task.sleep(for: .milliseconds(60))
        let count = player.search.asked.count
        try await Task.sleep(for: .milliseconds(100))
        #expect(player.search.asked.count == count)
        // A file got another name: the count is the same.
        player.entries["/w"] = Samples.entries("cc.ts")
        try player.tell(player.search.progress)
        #expect(await eventually { search.results.rows.map(\.path) == ["/w/cc.ts"] })
    }

    @Test("the rows before stay until the answer, and only the last question counts")
    func latest() async throws {
        let (player, search) = try await start()
        defer { player.stop() }
        search.open {}
        search.ask("a")
        #expect(await eventually { search.answered == "a" })
        player.holdsAlso = ["file_search_query"]
        search.ask("b")
        try #require(await eventually { player.held.count == 1 })
        search.ask("d")
        search.ask("c")
        // One question at a time: the core would answer one of two with nothing.
        try await Task.sleep(for: .milliseconds(50))
        #expect(player.held.count == 1)
        player.answer(player.held[0])
        try #require(await eventually { player.held.count == 2 })
        #expect(search.results.rows.map(\.path) == ["/w/a.ts"] && search.answered == "a")
        player.answer(player.held[1])
        #expect(await eventually { search.results.rows.map(\.path) == ["/w/c.ts"] })
        #expect(player.search.asked == ["a", "b", "c"])
        // Without a text there is nothing to ask.
        search.ask(":4")
        #expect(search.results.rows.isEmpty && search.answered == ":4")
    }

    @Test("after closing nothing is asked, whatever still comes")
    func closes() async throws {
        let (player, search) = try await start()
        defer { player.stop() }
        player.search.progress = growing
        search.open {}
        search.ask("a")
        #expect(await eventually { search.answered == "a" })
        search.close()
        #expect(await eventually { player.search.calls == ["open", "close"] })
        let count = player.search.asked.count
        try player.tell(growing)
        try await Task.sleep(for: .milliseconds(100))
        #expect(player.search.asked.count == count && search.index == nil)
    }

    @Test("the next popup waits for the question that the last one left behind")
    func reopens() async throws {
        let (player, search) = try await start()
        defer { player.stop() }
        player.holdsAlso = ["file_search_query"]
        search.open {}
        search.ask("a")
        try #require(await eventually { player.held.count == 1 })
        search.close()
        search.open {}
        search.ask("b")
        try await Task.sleep(for: .milliseconds(50))
        #expect(player.held.count == 1)
        player.answer(player.held[0])
        try #require(await eventually { player.held.count == 2 })
        #expect(search.results.rows.isEmpty)
        player.answer(player.held[1])
        #expect(await eventually { search.results.rows.map(\.path) == ["/w/b.ts"] })
    }

    @Test("says why it does not work")
    func fails() async throws {
        let (player, search) = try await start()
        defer { player.stop() }
        player.search.failure = "No such folder"
        search.open {}
        search.ask("a")
        #expect(await eventually { search.error == "No such folder" })
    }

    @Test("it goes with its window")
    func freed() async throws {
        let window = try await TabsPlayer()
        defer { window.stop() }
        weak var left: FileSearch?
        do {
            let search = FileSearch(workspace: window.player.store)
            left = search
            search.open {}
            search.ask("a")
            #expect(await eventually { search.answered == "a" })
            search.close()
        }
        #expect(await eventually { left == nil })
    }
}
