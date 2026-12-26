import Foundation
import Testing

@testable import NibtreeKit

/// Windows without a screen, on the real core's window book and its `state.json`. In the same suite as the tests of the
/// settings, so that they run one after the other. None of them quits: that would end the session for all tests
/// (src-tauri/native/src/tests/windows.rs has those).
extension RealCoreTests {
    /// What a real window has, but for the window.
    @MainActor
    private final class Window {
        let label: String
        let client: CoreClient
        let store: WorkspaceStore
        let settings: SettingsStore
        let opener: WindowOpener
        var focused: [String] = []

        init(_ client: CoreClient, _ start: WindowStart) async {
            self.client = client
            label = start.label
            store = WorkspaceStore(client: client, windowLabel: label)
            settings = SettingsStore(client: client, windowLabel: label)
            opener = WindowOpener(client: client, windowLabel: label, store: store, settings: settings)
            opener.focus = { [weak self] in
                self?.focused.append($0)
                return true
            }
            let loading = Task { [settings] in
                await settings.load()
            }
            await opener.begin(start, launchPath: nil, loading: loading)
            await opener.finish()
        }

        func close() async throws {
            opener.close()
            try await client.windowClosed(label)
            await settings.close()
            client.releaseWindow(label)
        }
    }

    private static let screens = [WindowBounds(x: 0, y: 0, width: 1440, height: 900)]

    /// The folders of each window that comes back.
    private func savedFolders(_ client: CoreClient) async throws -> [[String]] {
        let windows = try await client.loadConfig(configName: .state)?["windows"]?.items ?? []
        return windows.map { $0["folders"]?.texts ?? [] }
    }

    @MainActor
    @Test("two windows open, share no folder, close, and the last one comes back")
    func windows() async throws {
        let client = try RealCore.client()
        try RealCore.removeSettings()
        let first = try await RealCore.newRepository(client)
        let second = try await RealCore.newFolder(client)
        let starts = try await client.restoreWindows(screens: Self.screens, launchFolder: false)
        #expect(starts == [.usual])
        let main = await Window(client, .usual)
        #expect(main.opener.content == .nothing)
        #expect(await main.opener.open(folderPath: first))
        await main.opener.finish()
        #expect(try await savedFolders(client) == [[first]])

        try await client.windowMoved(to: WindowBounds(x: 40, y: 60, width: 1200, height: 800), window: "main")
        let opened = try #require(await main.opener.openWindow(WindowContent(folderPaths: [second])))
        #expect(!opened.existing)
        #expect(opened.window.position == WindowPosition(x: 68, y: 88))
        let other = await Window(client, opened.window)
        #expect(other.opener.content.folderPaths == [second])
        #expect(try await savedFolders(client) == [[first], [second]])

        // The same folder again, also by another way to write it, and one inside it.
        #expect(await other.opener.open(folderPath: "\(first)/.") == false)
        #expect(other.focused == ["main"])
        let again = try await client.openWindow(WindowContent(folderPaths: [second]), from: "main")
        #expect(again.existing)
        #expect(again.window.label == other.label)
        let inside = "\(first)/inside é"
        try FileManager.default.createDirectory(atPath: inside, withIntermediateDirectories: true)
        #expect(await other.opener.open(folderPath: inside))
        #expect(other.focused == ["main"])
        #expect(other.store.repositories.map(\.root) == [first])
        try await client.windowFocused(other.label)

        try await main.close()
        #expect(try await savedFolders(client) == [[inside]])
        try await other.close()
        #expect(try await savedFolders(client) == [[inside]])
        let next = try await client.restoreWindows(screens: Self.screens, launchFolder: false)
        #expect(next == [WindowStart(label: "main", open: WindowContent(folderPaths: [inside]))])
        try await client.windowClosed("main")
    }

    @MainActor
    @Test("a saved window off every screen, and one whose folder is gone")
    func savedWindows() async throws {
        let client = try RealCore.client()
        try RealCore.removeSettings()
        let folder = try await RealCore.newFolder(client)
        let file = "\(folder)/w é.nibtree-workspace"
        try await client.writeWorkspaceFile(filePath: file, folders: [folder])
        let state = """
            {"windows":[
            {"folders":["\(folder)"],"workspaceFile":"\(file)",
            "bounds":{"x":40,"y":60,"width":1200,"height":800}},
            {"folders":["\(folder)/gone"],"workspaceFile":null,"bounds":{"x":9000,"y":60,"width":500,"height":400}},
            "no window"]}
            """
        try FileManager.default.createDirectory(at: RealCore.settingsFolder, withIntermediateDirectories: true)
        try RealCore.write(state, to: RealCore.settingsFolder.appendingPathComponent("state.json").path)

        var check = ReplyCheck("native_window_restore")
        let starts = try await check.run(
            client, ["screens": Self.screens, "launchFolder": false], as: [WindowStart].self)
        #expect(check.problems == [])
        try #require(starts.count == 2)
        #expect(starts[0].label == "main")
        #expect(starts[0].position == WindowPosition(x: 40, y: 60))
        #expect(starts[1].position == nil)
        #expect(starts[1].size == WindowSize(width: 960, height: 600))

        let main = await Window(client, starts[0])
        let gone = await Window(client, starts[1])
        #expect(main.opener.content == WindowContent(folderPaths: [folder], workspaceFile: file))
        #expect(main.store.workspace?.name == "w é")
        #expect(gone.store.problem?.title == "Could not open gone")
        #expect(try await savedFolders(client) == [[folder], []])
        try await gone.close()
        try await main.close()
        #expect(try await savedFolders(client) == [[folder]])
    }

    @MainActor
    @Test(
        "the messy demo in one window and a repository inside it in another",
        .enabled(if: RealCore.messyDemo != nil, "NIBTREE_MESSY_DEMO is not set"))
    func windowInsideAnother() async throws {
        let client = try RealCore.client()
        try RealCore.removeSettings()
        let demo = try #require(RealCore.messyDemo)
        _ = try await client.restoreWindows(screens: Self.screens, launchFolder: true)
        let main = await Window(client, .usual)
        #expect(await main.opener.open(folderPath: demo))
        let inside = WindowContent(folderPaths: ["\(demo)/apps/web"])
        let opened = try #require(await main.opener.openWindow(inside))
        #expect(!opened.existing)
        let other = await Window(client, opened.window)
        #expect(other.store.repositories.map(\.name) == ["web", "ui", "tool"])
        #expect(main.store.repositories.count == 11)
        #expect(main.focused + other.focused == [])
        try await other.close()
        try await main.close()
    }
}
