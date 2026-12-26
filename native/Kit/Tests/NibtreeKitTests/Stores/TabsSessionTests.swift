import Foundation
import Testing

@testable import NibtreeKit

/// Tabs that come back with their workspace, and what must not overwrite them.
@MainActor
@Suite("Tabs of the last session", .timeLimit(.minutes(2)))
struct TabsSessionTests {
    @Test("tabs are saved a moment after a change, and come back with their flags and places")
    func comesBack() async throws {
        let window = try await TabsPlayer()
        defer { window.stop() }
        window.openAll("a", "b", "c")
        window.tabs.setPinned("/w/c.ts", true)
        window.tabs.openFile("/w/d.ts")
        window.tabs.activate("/w/b.ts", in: 0)
        #expect(await eventually { window.savedPaths("/w") == window.tabs.all.map(\.path) })
        let names = window.names
        #expect(names == ["c^", "d*", "a", "b"])
        await window.open(["/v"])
        #expect(window.names == [])
        await window.open(["/w"])
        #expect(window.names == names)
        #expect(window.tabs.shown == "/w/b.ts")
        #expect(window.settings.state.openTabs.order == ["/w"])
    }

    @Test("leaving a workspace saves its tabs at once")
    func leaves() async throws {
        let window = try await TabsPlayer(saveDelay: .seconds(60))
        defer { window.stop() }
        window.openAll("a")
        #expect(window.savedPaths("/w") == [])
        await window.open(["/v"])
        #expect(window.savedPaths("/w") == ["/w/a.ts"])
        window.tabs.openFile("/v/v.ts")
        window.tabs.saveNow()
        #expect(window.savedPaths("/v") == ["/v/v.ts"])
        window.player.store.closeWorkspace()
        #expect(window.savedPaths("/v") == ["/v/v.ts"])
        #expect(window.settings.state.openTabs.order == ["/w", "/v"])
    }

    @Test("files that are gone or outside the workspace are left out; what is saved stays until something changes")
    func leftOut() async throws {
        let window = try await TabsPlayer([])
        defer { window.stop() }
        window.save(["/w/gone.ts", "/w/a.ts", "/v/v.ts", "/w/b.ts"], active: "/w/gone.ts", for: "/w")
        await window.open(["/w"])
        #expect(window.names == ["a", "b"])
        #expect(window.tabs.shown == "/w/a.ts")
        #expect(window.player.notes.isEmpty)
        window.tabs.saveNow()
        #expect(window.savedPaths("/w").count == 4)
        window.openAll("c")
        window.tabs.saveNow()
        #expect(window.savedPaths("/w") == ["/w/a.ts", "/w/c.ts", "/w/b.ts"])
    }

    @Test("a core that does not answer opens nothing, and leaving keeps what is saved")
    func noAnswer() async throws {
        let window = try await TabsPlayer([])
        defer { window.stop() }
        window.save(["/w/a.ts", "/w/b.ts"], for: "/w")
        window.player.cannotLook = true
        await window.open(["/w"])
        #expect(window.names == [])
        window.tabs.saveNow()
        window.player.store.closeWorkspace()
        #expect(window.savedPaths("/w") == ["/w/a.ts", "/w/b.ts"])
    }

    @Test("a tab opened before the answer keeps the old ones away, also when it closed again")
    func openedMeanwhile() async throws {
        let window = try await TabsPlayer([])
        defer { window.stop() }
        window.save(["/w/a.ts"], for: "/w")
        window.player.holdsAlso = ["files_exist"]
        await window.player.store.open(folderPath: "/w")
        #expect(await eventually { !window.player.held.isEmpty })
        window.openAll("b")
        await window.tabs.closeShown()
        window.player.answer(window.player.held.removeFirst())
        #expect(await eventually { !window.tabs.isRestoring })
        #expect(window.names == [])
    }

    @Test("an answer for a workspace that closed is not used for the next one")
    func otherWorkspace() async throws {
        let window = try await TabsPlayer([])
        defer { window.stop() }
        window.save(["/w/a.ts"], for: "/w")
        window.player.holdsAlso = ["files_exist"]
        await window.player.store.open(folderPath: "/w")
        #expect(await eventually { !window.player.held.isEmpty })
        await window.player.store.open(folderPath: "/v")
        window.player.answer(window.player.held.removeFirst())
        #expect(await eventually { !window.tabs.isRestoring })
        try await Task.sleep(for: .milliseconds(100))
        #expect(window.tabs.all.isEmpty)
        #expect(window.savedPaths("/w") == ["/w/a.ts"])
    }

    @Test("nothing is saved or opened while the setting is off")
    func off() async throws {
        let window = try await TabsPlayer([])
        defer { window.stop() }
        window.save(["/w/a.ts"], for: "/w")
        window.settings.set(Preferences.reopenTabsOnStart, to: false)
        await window.open(["/w"])
        #expect(window.names == [])
        window.openAll("b")
        window.tabs.saveNow()
        #expect(window.savedPaths("/w") == ["/w/a.ts"])
    }

    @Test("the tab limit holds for tabs that come back, the last ones stay")
    func limit() async throws {
        let window = try await TabsPlayer([])
        defer { window.stop() }
        window.save(["/w/a.ts", "/w/b.ts", "/w/c.ts", "/w/d.ts"], active: "/w/a.ts", for: "/w")
        window.settings.set(Preferences.tabLimit, to: 2)
        await window.open(["/w"])
        #expect(window.names == ["a", "d"])
    }

    /// a.ts on the left with a place, b.ts and a.ts below each other on the right.
    private func grid(_ window: TabsPlayer) -> TabSession {
        let position = TabPosition(line: 7, column: 3, topLine: 2.5)
        let a = TabSession.Tab(path: "/w/a.ts", position: position)
        let session = TabSession(
            [
                TabSession.Group(tabs: [a], active: "/w/a.ts"),
                TabSession.Group(tabs: [TabSession.Tab(path: "/w/b.ts")], active: "/w/b.ts"),
                TabSession.Group(tabs: [a], active: "/w/a.ts"),
            ], layout: .split(.right, ratio: 0.3, .group(0), .split(.down, ratio: 0.6, .group(1), .group(2))),
            focused: 1)
        window.settings.update { $0.openTabs.save(session, for: "/w") }
        return session
    }

    @Test("a split session comes back with its groups, their sizes and the focused one")
    func split() async throws {
        let window = try await TabsPlayer([])
        defer { window.stop() }
        let session = grid(window)
        await window.open(["/w"])
        #expect(window.strips == ["a", "b", "a"])
        #expect(window.tabs.shown == "/w/b.ts")
        #expect(window.tabs.position(of: "/w/a.ts")?.line == 7)
        window.tabs.saveNow()
        #expect(window.settings.state.openTabs["/w"] == session)
        window.tabs.setRatio(0.5, at: "", isDone: true)
        await window.open(["/v"])
        #expect(window.strips == [""])
        await window.open(["/w"])
        #expect(window.tabs.groups.layout.rects()[1]?.x == 0.5)
    }

    @Test("a group whose files are gone is left out; with Split editor off all of them come back as one")
    func splitLeftOut() async throws {
        let window = try await TabsPlayer([])
        defer { window.stop() }
        _ = grid(window)
        window.player.entries["/w"] = Samples.entries("a.ts")
        await window.open(["/w"])
        #expect(window.strips == ["a", "a"])
        #expect(window.tabs.groups.layout == .split(.right, ratio: 0.3, .group(0), .group(1)))

        let single = try await TabsPlayer([])
        defer { single.stop() }
        _ = grid(single)
        single.settings.set(Preferences.splitEditor, to: false)
        await single.open(["/w"])
        #expect(single.strips == ["a b"])
        #expect(single.tabs.shown == "/w/b.ts")
    }

    @Test("more tabs than the core looks at in one call all come back")
    func many() async throws {
        let window = try await TabsPlayer([])
        defer { window.stop() }
        window.player.entries["/w"] = (0..<90).map {
            DirEntry(name: "\($0).ts", isDir: false, ignored: false, isRepo: false)
        }
        let groups = [0..<45, 45..<90].map { range in
            TabSession.Group(tabs: range.map { TabSession.Tab(path: "/w/\($0).ts") })
        }
        window.settings.update { $0.openTabs.save(TabSession(groups), for: "/w") }
        await window.open(["/w"])
        #expect(window.tabs.all.count == 90)
        #expect(window.player.commands.filter { $0 == "files_exist" }.count == 2)
    }

    @Test("a folder added makes it another workspace, whose tabs are saved too")
    func addedFolder() async throws {
        let window = try await TabsPlayer()
        defer { window.stop() }
        window.openAll("a")
        window.tabs.saveNow()
        await window.player.store.addFolder(folderPath: "/v")
        #expect(await eventually { window.savedPaths("/w\n/v") == ["/w/a.ts"] })
        #expect(window.savedPaths("/w") == ["/w/a.ts"])
    }

    @Test("the menu bar and the status bar follow the tab that shows")
    func screen() async throws {
        let window = try await TabsPlayer(["/w", "/v"])
        defer { window.stop() }
        var inputs = MenuInputs()
        inputs.read(window.tabs)
        var nothing = MenuInputs()
        nothing.groups.isEnabled = true
        #expect(inputs == nothing)
        window.openAll("a")
        window.tabs.openFile("/v/v.ts", pin: true)
        window.tabs.setPinned("/v/v.ts", true)
        await window.tabs.close(["/w/a.ts"])
        inputs.read(window.tabs)
        #expect(inputs.shownView == .file)
        #expect(inputs.tabCount == 1 && inputs.closedTabCount == 1 && inputs.isTabPinned)
        let (store, changes) = (window.player.store, ChangesStore())
        #expect(store.screenRepository(changes, shownTab: window.tabs.shown) == .repository(root: "/v"))
        #expect(store.screenRepository(changes, shownTab: "commit:abcd@/w") == .repository(root: "/w"))
        #expect(store.screenRepository(changes, shownTab: "/elsewhere/a.ts") == .outside)
        #expect(store.screenRepository(changes, shownTab: "terminal:1") == .active)
    }
}
