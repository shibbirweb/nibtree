import Testing

@testable import NibtreeKit

@Suite("Recent files of a window", .serialized)
@MainActor
struct RecentFilesStoreTests {
    private func start(
        _ folders: [String] = ["/w"], _ change: (SettingsStore) -> Void = { _ in }
    ) async throws -> (window: TabsPlayer, recent: RecentFilesStore) {
        let window = try await TabsPlayer([])
        change(window.settings)
        await window.settings.load()
        let recent = RecentFilesStore(tabs: window.tabs)
        await window.open(folders)
        return (window, recent)
    }

    private func save(_ paths: [String], for workspaceId: String, in settings: SettingsStore) {
        let files = paths.map { RecentFile(filePath: $0, isEdited: false) }
        settings.update { $0.recentFiles.save(RecentFileList(files), for: workspaceId) }
    }

    @Test("follows the tab that shows, and marks the edited ones")
    func follows() async throws {
        let (window, recent) = try await start()
        defer { window.stop() }
        for (name, count) in [("a", 1), ("b", 2)] {
            window.openAll(name)
            #expect(await eventually { recent.list.files.count == count })
        }
        #expect(recent.list.paths == ["/w/b.ts", "/w/a.ts"])
        window.tabs.setDirty("/w/a.ts", true)
        #expect(await eventually { recent.list.files.last?.isEdited == true })
        #expect(recent.list.paths == ["/w/b.ts", "/w/a.ts"])
        window.tabs.openFile("/w/a.ts")
        #expect(await eventually { recent.list.paths == ["/w/a.ts", "/w/b.ts"] })
        #expect(window.settings.state.recentFiles["/w"] == recent.list)
        // Neither a terminal nor a new text joins.
        window.tabs.openOther("terminal:1")
        #expect(await eventually { window.tabs.shown == "terminal:1" })
        window.tabs.newUntitled()
        window.openAll("c")
        #expect(await eventually { recent.list.paths == ["/w/c.ts", "/w/a.ts", "/w/b.ts"] })
    }

    @Test("a file taken off comes back only when it shows again")
    func removes() async throws {
        let (window, recent) = try await start()
        defer { window.stop() }
        window.openAll("a")
        window.tabs.setDirty("/w/a.ts", true)
        #expect(await eventually { recent.list.files.first?.isEdited == true })
        recent.remove("/w/a.ts")
        #expect(recent.list.isEmpty && window.settings.state.recentFiles["/w"] == nil)
        window.tabs.keep("/w/a.ts")
        window.tabs.setPinned("/w/a.ts", true)
        window.openAll("b")
        #expect(await eventually { recent.list.paths == ["/w/b.ts"] })
    }

    @Test("a start keeps the order of the list")
    func restores() async throws {
        let paths = ["/w/a.ts", "/w/b.ts", "/w/c.ts"]
        let window = try await TabsPlayer([])
        await window.settings.load()
        save(paths, for: "/w", in: window.settings)
        window.save(["/w/c.ts", "/w/b.ts", "/w/a.ts"], active: "/w/a.ts", for: "/w")
        let recent = RecentFilesStore(tabs: window.tabs)
        await window.open(["/w"])
        defer { window.stop() }
        #expect(await eventually { window.tabs.shown == "/w/a.ts" && !recent.list.isEmpty })
        try await Task.sleep(for: .milliseconds(50))
        #expect(recent.list.paths == paths)
    }

    @Test("each workspace has its own, and a file of another one does not join")
    func workspaces() async throws {
        let (window, recent) = try await start()
        defer { window.stop() }
        window.openAll("a")
        #expect(await eventually { recent.list.paths == ["/w/a.ts"] })
        await window.open(["/v"])
        window.tabs.openFile("/v/v.ts", pin: true)
        #expect(await eventually { recent.list.paths == ["/v/v.ts"] })
        window.tabs.openFile("/w/b.ts", pin: true)
        #expect(await eventually { window.tabs.shown == "/w/b.ts" })
        try await Task.sleep(for: .milliseconds(50))
        #expect(recent.list.paths == ["/v/v.ts"])
        #expect(window.settings.state.recentFiles["/w"]?.paths == ["/w/a.ts"])
    }

    @Test("off it follows nothing, and what was saved stays until it is on again")
    func off() async throws {
        let (window, recent) = try await start()
        defer { window.stop() }
        window.openAll("a")
        #expect(await eventually { recent.list.paths == ["/w/a.ts"] })
        window.settings.set(Preferences.recentFiles, to: false)
        #expect(await eventually { recent.list.isEmpty })
        window.openAll("b")
        try await Task.sleep(for: .milliseconds(50))
        #expect(recent.list.isEmpty)
        #expect(window.settings.state.recentFiles["/w"]?.paths == ["/w/a.ts"])
        window.settings.set(Preferences.recentFiles, to: true)
        #expect(await eventually { recent.list.paths == ["/w/b.ts", "/w/a.ts"] })
    }

    @Test("before the settings are read nothing is followed, so the saved list is not lost")
    func early() async throws {
        let window = try await TabsPlayer()
        defer { window.stop() }
        let recent = RecentFilesStore(tabs: window.tabs)
        window.openAll("a")
        try await Task.sleep(for: .milliseconds(50))
        #expect(recent.list.isEmpty && window.settings.state.recentFiles["/w"] == nil)
        await window.settings.load()
        #expect(await eventually { recent.list.paths == ["/w/a.ts"] })
    }
}
