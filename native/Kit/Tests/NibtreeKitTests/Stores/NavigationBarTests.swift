import Testing

@testable import NibtreeKit

/// The Navigation Bar of a window, on a core that the test plays. Here a list is drawn only when the test says so.
@Suite("Navigation Bar of a window", .serialized)
@MainActor
struct NavigationBarTests {
    private func start(
        _ folders: [String] = ["/w"], settings: (SettingsStore) -> Void = { _ in }
    ) async throws -> (window: TextsPlayer, bar: NavigationBar) {
        let window = try await TextsPlayer([], settings: settings)
        window.player.entries["/w"] = Samples.entries("lib/", "src/", "a.ts", "b.ts")
        window.player.entries["/w/src"] = Samples.entries("deep/", "c.ts")
        window.player.entries["/w/src/deep"] = []
        window.player.disk["/w/src/c.ts"] = DiskText(text: "one\n")
        if !folders.isEmpty {
            await window.window.open(folders)
        }
        return (window, NavigationBar(texts: window.texts))
    }

    private func names(_ bar: NavigationBar) -> [String] { bar.entries.map(\.name.text) }

    private func selected(_ bar: NavigationBar) -> String? {
        bar.entries.indices.contains(bar.selected) ? bar.entries[bar.selected].name.text : nil
    }

    private func loaded(_ bar: NavigationBar) async {
        #expect(await eventually { !bar.isLoading })
    }

    @Test("opens on the folder of the file, with the file selected, and moves through folders")
    func moving() async throws {
        let (window, bar) = try await start()
        defer { window.stop() }
        try await window.open("a.ts")
        bar.jump()
        #expect(bar.place == .group(0) && bar.isLoading && bar.message == "Loading...")
        await loaded(bar)
        #expect(names(bar) == ["lib", "src", "a.ts", "b.ts"] && selected(bar) == "a.ts")
        bar.goInto()
        #expect(bar.crumbs.map(\.name) == ["w", "a.ts"])
        bar.selected = 1
        bar.goInto()
        // Nothing of the folder before can be picked meanwhile.
        bar.pick()
        await loaded(bar)
        #expect(bar.isOpen && bar.crumbs.map(\.name) == ["w", "src"] && names(bar) == ["deep", "c.ts"])
        bar.pick()
        await loaded(bar)
        #expect(bar.crumbs.map(\.name) == ["w", "src", "deep"] && bar.message == "Empty folder")
        bar.goUp()
        await loaded(bar)
        #expect(selected(bar) == "deep")
        bar.goUp()
        await loaded(bar)
        #expect(selected(bar) == "src")
        bar.goUp()
        #expect(bar.openIndex == 0 && window.tabs.shown == "/w/a.ts")
    }

    @Test("a file opens once the list is out of the window, and the keyboard is not given back before")
    func picking() async throws {
        let (window, bar) = try await start()
        defer { window.stop() }
        let text = try await window.open("a.ts")
        bar.jump()
        bar.listAppeared(bar.turn)
        await loaded(bar)
        bar.query = "b"
        #expect(names(bar) == ["lib", "b.ts"] || names(bar) == ["b.ts", "lib"])
        bar.selected = names(bar).firstIndex(of: "b.ts") ?? 0
        let focused = text.focused
        bar.pick()
        #expect(!bar.isOpen && !bar.returnsKeyboard)
        try await Task.sleep(for: .milliseconds(50))
        #expect(window.tabs.shown == "/w/a.ts")
        bar.listWent(bar.turn)
        #expect(await eventually { window.tabs.shown == "/w/b.ts" })
        #expect(text.focused == focused)
    }

    @Test("a query that matches nothing leads to Search Everywhere, and Escape takes the query first")
    func searching() async throws {
        let (window, bar) = try await start()
        defer { window.stop() }
        var searched: [String] = []
        bar.search = { searched.append($0) }
        bar.jump()
        await loaded(bar)
        bar.query = "zz"
        #expect(names(bar) == [#"Search everywhere for "zz""#])
        bar.escape()
        #expect(bar.isOpen && bar.query.isEmpty && names(bar).count == 4)
        bar.query = " zz "
        bar.pick()
        #expect(bar.returnsKeyboard && bar.isOnItsWay)
        #expect(await eventually { searched == ["zz"] })
        #expect(!bar.isOnItsWay)
        bar.jump()
        bar.escape()
        #expect(!bar.isOpen && bar.returnsKeyboard)
    }

    @Test("a late answer is dropped, and a folder that cannot be read says why")
    func late() async throws {
        let (window, bar) = try await start()
        defer { window.stop() }
        try await window.open("a.ts")
        window.player.holdsAlso = ["list_directories"]
        bar.jump()
        #expect(await eventually { window.player.held.count == 1 })
        bar.close()
        bar.jump()
        #expect(await eventually { window.player.held.count == 2 })
        window.player.entries["/w"] = Samples.entries("new.ts")
        window.player.answer(window.player.held[1])
        await loaded(bar)
        #expect(names(bar) == ["new.ts"])
        window.player.entries["/w"] = Samples.entries("old.ts")
        window.player.answer(window.player.held[0])
        try await Task.sleep(for: .milliseconds(50))
        #expect(names(bar) == ["new.ts"])
        window.player.holdsAlso = []
        bar.close()
        window.player.entries["/w"] = nil
        bar.jump()
        await loaded(bar)
        #expect(bar.hasError && bar.message == "Folder does not exist")
    }

    @Test("a press on a crumb opens its list, on the open one closes it")
    func pressing() async throws {
        let (window, bar) = try await start()
        defer { window.stop() }
        window.tabs.openFile("/w/src/c.ts", pin: true)
        _ = try await window.text(of: "/w/src/c.ts")
        let target = bar.target(of: window.tabs.groups.focused)
        #expect(bar.crumbs(of: target).map(\.name) == ["w", "src", "c.ts"])
        bar.press(0, in: .group(0), for: target)
        await loaded(bar)
        #expect(selected(bar) == "src")
        bar.press(1, in: .group(0), for: target)
        await loaded(bar)
        #expect(bar.openIndex == 1 && selected(bar) == "c.ts")
        bar.press(1, in: .group(0), for: target)
        #expect(!bar.isOpen && bar.returnsKeyboard)
        bar.press(2, in: .group(0), for: target)
        bar.barGone(.group(1), for: target)
        #expect(bar.isOpen)
        bar.barGone(.group(0), for: target)
        #expect(!bar.isOpen && !bar.returnsKeyboard)
    }

    @Test("floats over a group without a bar, and stays closed under a dialog or without a folder")
    func places() async throws {
        let (window, bar) = try await start(["/w", "/v"])
        defer { window.stop() }
        bar.jump()
        #expect(bar.place == .group(0) && bar.crumbs.map(\.kind) == [.workspace, .folder])
        await loaded(bar)
        bar.goUp()
        #expect(names(bar) == ["w", "v"] && !bar.isLoading)
        bar.close()
        window.tabs.newUntitled()
        bar.jump()
        #expect(bar.place == .floating(0))
        bar.close()
        try await window.open("a.ts")
        window.window.settings.set(Preferences.fileToolbarBreadcrumbs, to: false)
        bar.jump()
        #expect(bar.place == .floating(0) && bar.crumbs.last?.name == "a.ts")
        bar.close()
        bar.isCovered = { true }
        bar.jump()
        #expect(!bar.isOpen)
        let (empty, none) = try await start([])
        defer { empty.stop() }
        none.jump()
        #expect(!none.isOpen)
    }
}
