import Testing

@testable import NibtreeKit

/// Going back and forward in a window, on a core that the test plays. What it asks the core shows that a step reads and
/// writes nothing.
@Suite("Back and Forward in a window", .serialized)
@MainActor
struct NavigationStoreTests {
    private static let long = (1...400).map { "line \($0)" }.joined(separator: "\n")

    private func start(
        _ folders: [String] = ["/w"], settings: (SettingsStore) -> Void = { _ in }
    ) async throws -> (window: TextsPlayer, navigation: NavigationStore) {
        let window = try await TextsPlayer([], settings: settings)
        for name in ["a", "b", "c", "d"] {
            window.player.disk["/w/\(name).ts"] = DiskText(text: Self.long)
        }
        window.player.disk["/v/v.ts"] = DiskText(text: "one\n")
        let navigation = NavigationStore(texts: window.texts)
        if !folders.isEmpty {
            await window.window.open(folders)
        }
        return (window, navigation)
    }

    private func words(_ places: [NavPlace]) -> [String] {
        places.map { place in
            if case .file(let file) = place { "\(FilePath.split(file.path.path).name):\(file.line + 1)" } else { "?" }
        }
    }

    private func now(_ navigation: NavigationStore) -> String? {
        navigation.history.current.flatMap { words([$0]).first }
    }

    /// The caret goes to a line, as by a click.
    private func click(_ line: Int, in text: PlainText) {
        text.panes.first?.show(line: line - 1, column: 2)
    }

    /// What the core was asked for since then, without what only keeps places.
    private func asked(_ window: TextsPlayer, since count: Int) -> [String] {
        window.player.commands.dropFirst(count).filter { $0 != "save_config" && $0 != "files_exist" }
    }

    @Test("notes where the caret comes to rest, and a tab that shows with the line it has")
    func noting() async throws {
        let (window, navigation) = try await start()
        defer { window.stop() }
        #expect(!navigation.canGoBack && navigation.history.current == nil)
        let first = try await window.open("a.ts")
        click(5, in: first)
        click(200, in: first)
        #expect(words(navigation.history.back) == ["a.ts:5"])
        #expect(navigation.canGoBack && !navigation.canGoForward)
        try await window.open("b.ts")
        window.tabs.activate("/w/a.ts", in: window.tabs.groups.focused.id)
        #expect(words(navigation.history.back) == ["a.ts:5", "a.ts:200", "b.ts:1"])
        #expect(now(navigation) == "a.ts:200")
        window.tabs.newUntitled()
        #expect(now(navigation) == "a.ts:200")
    }

    @Test("a file that opens at a line is at no other place on its way")
    func arriving() async throws {
        let (window, navigation) = try await start()
        defer { window.stop() }
        try await window.open("a.ts")
        try await window.texts.show("/w/b.ts", at: TextPlace(line: 300))
        #expect(words(navigation.history.back) == ["a.ts:1"])
        #expect(now(navigation) == "b.ts:300")
        try await window.texts.show("/w/b.ts", at: TextPlace(line: 20))
        #expect(words(navigation.history.back) == ["a.ts:1", "b.ts:300"])
    }

    @Test("a step shows the tab and moves the caret, and reads, writes and closes nothing")
    func stepping() async throws {
        let (window, navigation) = try await start()
        defer { window.stop() }
        let first = try await window.open("a.ts")
        click(200, in: first)
        first.apply([TextChange(from: 0, to: 0, insert: "new ")])
        let second = try await window.open("b.ts")
        click(100, in: second)
        let (tabs, count) = (window.tabs.all, window.player.commands.count)
        let texts = (first.text, second.text)
        await navigation.goBack()
        #expect(window.tabs.shown == "/w/b.ts" && second.panes.first?.place.line == 1)
        await navigation.goBack()
        #expect(window.tabs.shown == "/w/a.ts" && first.panes.first?.place.line == 200)
        #expect(!navigation.isTraveling && navigation.canGoForward)
        await navigation.goForward()
        await navigation.goForward()
        #expect(window.tabs.shown == "/w/b.ts" && second.panes.first?.place.line == 100)
        #expect(window.tabs.all == tabs)
        #expect(first.text == texts.0 && second.text == texts.1)
        #expect(window.tabs.all.first { $0.path == "/w/a.ts" }?.isDirty == true)
        let reads = asked(window, since: count).filter { $0.hasSuffix("worktree_file") }
        #expect(reads.isEmpty, "\(reads)")
    }

    @Test("a tab that closed opens again, and the preview tab stays open")
    func closedTab() async throws {
        let (window, navigation) = try await start()
        defer { window.stop() }
        click(200, in: try await window.open("a.ts"))
        await window.tabs.close(["/w/a.ts"], in: window.tabs.groups.focused.id)
        window.tabs.openFile("/w/b.ts")
        _ = try await window.text(of: "/w/b.ts")
        #expect(window.window.names == ["b*"])
        await navigation.goBack()
        #expect(window.tabs.shown == "/w/a.ts")
        #expect(Set(window.window.names) == ["b", "a*"])
        #expect(window.texts.editor(of: "/w/a.ts")?.place.line == 200)
        await navigation.goForward()
        #expect(window.tabs.shown == "/w/b.ts" && Set(window.window.names) == ["b", "a*"])
    }

    @Test("a file that is gone is passed over, and with nothing left it is said")
    func goneFile() async throws {
        let (window, navigation) = try await start()
        defer { window.stop() }
        for name in ["a", "b", "c"] {
            try await window.open("\(name).ts")
        }
        await window.tabs.close(["/w/b.ts"], in: window.tabs.groups.focused.id)
        window.player.entries["/w"] = Samples.entries("a.ts", "c.ts", "d.ts")
        await navigation.goBack()
        #expect(window.tabs.shown == "/w/a.ts")
        #expect(window.notes.isEmpty)
        await navigation.goForward()
        await window.tabs.close(["/w/a.ts"], in: window.tabs.groups.focused.id)
        window.player.entries["/w"] = Samples.entries("c.ts")
        await navigation.goBack()
        #expect(window.tabs.shown == "/w/c.ts")
        #expect(window.player.notes.map(\.title) == ["Nothing left to go back to"])
        #expect(window.player.notes.map(\.detail) == ["Those places no longer exist."])
        #expect(!navigation.canGoBack)
    }

    @Test("a tab whose file goes away on the disk forgets its places")
    func deletedUnderTab() async throws {
        let (window, navigation) = try await start()
        defer { window.stop() }
        let text = try await window.open("a.ts")
        try await window.open("b.ts")
        window.tabs.activate("/w/a.ts", in: window.tabs.groups.focused.id)
        click(300, in: text)
        window.player.disk["/w/a.ts"] = nil
        try window.touch()
        #expect(await eventually { words(navigation.history.back) == ["b.ts:1"] })
        #expect(navigation.history.current == nil)
    }

    @Test("a line past the end of a shorter file is its last one, and what was ahead stays")
    func shorterFile() async throws {
        let (window, navigation) = try await start()
        defer { window.stop() }
        let text = try await window.open("a.ts")
        click(390, in: text)
        try await window.open("b.ts")
        window.player.write("one\ntwo\nthree", to: "/w/a.ts")
        try window.touch()
        _ = await eventually { window.texts.file(at: "/w/a.ts")?.isStale == true }
        await navigation.goBack()
        #expect(await eventually { text.lineCount == 3 })
        #expect(words(navigation.history.forward) == ["b.ts:1"])
        #expect(words(navigation.history.back) == ["a.ts:1"])
        #expect(text.panes.first?.place.line == 3)
    }

    @Test("goes to the group that shows the file, and one step at a time")
    func groups() async throws {
        let (window, navigation) = try await start()
        defer { window.stop() }
        click(200, in: try await window.open("a.ts"))
        window.tabs.split("/w/a.ts", .right)
        let right = window.tabs.groups.focused.id
        try await window.open("b.ts")
        window.tabs.focusGroup(at: 0)
        try await window.open("c.ts")
        async let first: Void = navigation.goBack()
        async let second: Void = navigation.goBack()
        _ = await (first, second)
        #expect(window.tabs.shown == "/w/a.ts")
        await navigation.goBack()
        #expect(window.tabs.shown == "/w/b.ts" && window.tabs.groups.focused.id == right)
    }

    @Test("another workspace begins with no places")
    func otherFolder() async throws {
        let (window, navigation) = try await start()
        defer { window.stop() }
        try await window.open("a.ts")
        try await window.open("b.ts")
        #expect(navigation.canGoBack)
        await window.window.open(["/v"])
        #expect(await eventually { !navigation.canGoBack && navigation.history.current == nil })
        window.tabs.openFile("/v/v.ts", pin: true)
        _ = try await window.text(of: "/v/v.ts")
        #expect(now(navigation) == "v.ts:1" && !navigation.canGoBack)
    }
}
