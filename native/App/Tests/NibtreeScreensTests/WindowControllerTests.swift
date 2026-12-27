import AppKit
import NibtreeKit
import Testing

@testable import NibtreeScreens

/// Several windows: made at the start, opened, closed and kept at the end.
extension WindowSettingsTests {
    private static let twoWindows = #"""
        [{"label":"main","open":{"folderPaths":[],"workspaceFile":null},
        "position":{"x":40,"y":60},"size":{"width":960,"height":600}},
        {"label":"window-2","open":{"folderPaths":[],"workspaceFile":null},"position":null,"size":null}]
        """#

    private func answeringCore() throws -> (AnsweringCore, CoreClient) {
        let core = AnsweringCore([
            "native_window_restore": Self.twoWindows, "config_dir": #""/nowhere""#,
            "load_config": #"{"uiFontSize":16}"#,
        ])
        let client = CoreClient(transport: core)
        try client.start()
        return (core, client)
    }

    /// The controller of the test before, on the core that all tests share.
    private static var last: WindowController?

    /// For the shared core, before a test writes its settings. Each controller has a window `main`. That one writes its
    /// own settings and lets go of the core a moment after it closed, which ends the events of its label: also those of
    /// a newer window, which then hears of nothing.
    func newController(_ client: CoreClient) async -> WindowController {
        await Self.last?.finishLeaving()
        let controller = WindowController(client: client, shareLook: looks.use)
        Self.last = controller
        return controller
    }

    private func closeAll(_ controller: WindowController) {
        controller.windows.forEach { $0.close() }
    }

    @Test("puts a window where the core says, counted from the top left of the first screen")
    func places() throws {
        let window = MainWindow(named: "Place", client: CoreClient(transport: SilentCore()))
        defer { window.close() }
        let start = WindowStart(
            label: "main", position: WindowPosition(x: 40, y: 60), size: WindowSize(width: 960, height: 600))
        window.place(at: start)
        #expect(window.placeInBook == WindowBounds(x: 40, y: 60, width: 960, height: 600))
        #expect(window.contentView?.frame.size == NSSize(width: 960, height: 600))
        let screen = try #require(NSScreen.screens.first)
        #expect(window.frame.maxY == screen.frame.height - 60)
        window.place(at: .usual)
        #expect(window.contentView?.frame.size == NSSize(width: 1400, height: 880))
    }

    @Test("shows every window of the last session, and one that still reads leaves the fonts of the others alone")
    func restores() async throws {
        let (core, client) = try answeringCore()
        let controller = WindowController(client: client, shareLook: looks.use)
        defer { closeAll(controller) }
        await controller.start(launchPath: nil)
        #expect(controller.windows.map { $0.windowLabel } == ["main", "window-2"])
        #expect(controller.windows.allSatisfy { $0.isVisible })
        #expect(core.calls.first == "native_window_restore main")
        #expect(core.calls.contains("native_window_moved window-2"))
        #expect(looks.all.count >= 2)
        #expect(looks.all.allSatisfy { $0[Preferences.uiFontSize] == 16 })
        let given = TakenLooks()
        let reading = MainWindow(
            named: "Reading", client: CoreClient(transport: SilentCore()), shareLook: given.use)
        await reading.loadSettings(within: .milliseconds(50))
        #expect(given.all.isEmpty)
        reading.close()
    }

    @Test("a closed window leaves the session, and the ones open at the end stay in it")
    func closesAndQuits() async throws {
        let (core, client) = try answeringCore()
        let controller = WindowController(client: client, shareLook: looks.use)
        defer { closeAll(controller) }
        await controller.start(launchPath: nil)
        let second = try #require(controller.window(labeled: "window-2"))
        #expect(controller.windowShouldClose(second))
        second.close()
        #expect(controller.windows.map { $0.windowLabel } == ["main"])
        await controller.quit()
        let calls = core.calls
        let closed = try #require(calls.firstIndex(of: "native_window_closed window-2"))
        let quit = try #require(calls.firstIndex(of: "native_window_quit main"))
        #expect(closed < quit)
        #expect(calls.contains("release window-2"))
        #expect(!calls.contains("native_window_closed main"))
        // Nothing opens anymore.
        await controller.open(.nothing, from: controller.windows[0])
        #expect(controller.windows.count == 1)
    }

    @Test("starts and ends in time when the core does not answer")
    func silentCore() async throws {
        let controller = WindowController(client: CoreClient(transport: SilentCore()), shareLook: looks.use)
        defer { closeAll(controller) }
        let start = ContinuousClock.now
        await controller.start(launchPath: "/somewhere")
        #expect(controller.windows.map { $0.windowLabel } == ["main"])
        #expect(controller.windows.first?.isVisible == true)
        await controller.quit()
        #expect(ContinuousClock.now - start < .seconds(20))
    }

    @Test("a folder of a window that the core knows but the app never made gets that window")
    func windowNobodyHas() async throws {
        let core = AnsweringCore([
            "native_window_restore": "[]", "load_config": "{}",
            "native_window_open": #"""
                {"window":{"label":"window-7","open":null,"position":null,"size":null},"existing":true}
                """#,
            "open_workspace": #"{"root":"/x/é","name":"é","repos":[]}"#,
        ])
        let client = CoreClient(transport: core)
        try client.start()
        let controller = WindowController(client: client, shareLook: looks.use)
        defer { closeAll(controller) }
        await controller.start(launchPath: nil)
        #expect(!controller.focus("window-7"))
        await controller.open(WindowContent(folderPaths: ["/x/é"]), from: controller.windows[0])
        #expect(controller.windows.map { $0.windowLabel } == ["main", "window-7"])
        let made = try #require(controller.windows.last)
        #expect(await eventually { made.title == "é" })
        await controller.open(WindowContent(folderPaths: ["/x/é"]), from: controller.windows[0])
        #expect(controller.windows.count == 2)
    }

    @Test("a folder has one window, and the last window closed comes back")
    func realWindows() async throws {
        let client = try AppCore.client()
        let controller = await newController(client)
        try await client.saveConfig(configName: .state, value: .object([:]))
        let name = "földer 日本 \(UUID().uuidString)"
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(name, isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let content = WindowContent(folderPaths: [folder.path])

        defer { closeAll(controller) }
        await controller.start(launchPath: nil)
        let main = try #require(controller.windows.first)
        #expect(controller.windows.count == 1)
        await controller.open(content, from: main)
        #expect(controller.windows.count == 2)
        let second = try #require(controller.windows.last)
        #expect(await eventually { second.title == name })
        await controller.open(content, from: main)
        #expect(controller.windows.count == 2)
        await main.opener.open(folderPath: folder.path)
        #expect(main.store.folders.isEmpty)
        #expect(main.title == AppInfo.name)

        await second.saveAll()
        main.close()
        #expect(try await savedWindows(client, becomes: 1))
        second.close()
        let next = await newController(client)
        defer { closeAll(next) }
        await next.start(launchPath: nil)
        #expect(next.windows.map { $0.windowLabel } == ["main"])
        let back = try #require(next.windows.first)
        #expect(await eventually { back.title == name })
    }

    /// Waits until the file has this many windows.
    private func savedWindows(_ client: CoreClient, becomes count: Int) async throws -> Bool {
        for _ in 0..<500 {
            if case .array(let windows)? = try await client.loadConfig(configName: .state)?["windows"],
                windows.count == count {
                return true
            }
            try await Task.sleep(for: .milliseconds(20))
        }
        return false
    }
}
