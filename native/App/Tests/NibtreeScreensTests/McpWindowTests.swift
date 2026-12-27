import AppKit
import NibtreeKit
import Testing

@testable import NibtreeScreens

/// The windows behind the MCP server of the real core: its switches, pictures and clones. In the suite of the
/// settings, whose files they share.
extension WindowSettingsTests {
    /// Calls a tool as an agent does: its answer, as JSON.
    private func callTool(_ name: String, _ arguments: [String: Any], _ status: McpStatus) async throws -> Data {
        var request = URLRequest(url: try #require(URL(string: status.url)))
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("Bearer \(status.token ?? "")", forHTTPHeaderField: "Authorization")
        let params: [String: Any] = ["name": name, "arguments": arguments]
        let message: [String: Any] = ["jsonrpc": "2.0", "id": 1, "method": "tools/call", "params": params]
        request.httpBody = try JSONSerialization.data(withJSONObject: message)
        let session = URLSession(configuration: .ephemeral)
        defer { session.finishTasksAndInvalidate() }
        return try await session.data(for: request).0
    }

    private struct Answer: Decodable {
        struct Result: Decodable {
            let content: [Block]
            let isError: Bool?
        }

        struct Block: Decodable {
            let text: String?
            let data: String?
        }

        let result: Result
    }

    /// Turns the server on by the settings of a window, on a port that is free. Never the current app's.
    private func turnOn(_ window: MainWindow, _ server: McpServer) async throws -> McpStatus {
        window.settings.set(Preferences.mcpTools, to: ["clone_repository": true])
        for _ in 0..<10 {
            let port = Int.random(in: 20_000...40_000)
            // Before the switch, so that the usual port is never asked for.
            window.settings.set(Preferences.mcpPort, to: port)
            window.settings.set(Preferences.mcpEnabled, to: true)
            _ = await eventually { server.status?.port == port }
            if let status = server.status, status.running {
                return status
            }
        }
        throw SceneProblem("No free port: \(server.status?.error ?? server.problem ?? "no answer")")
    }

    @Test("a tool gets a picture of a window, also of one in the Dock, and the switch works after the first one closed")
    func serverOfTheApp() async throws {
        let client = try AppCore.client()
        try await client.saveConfig(configName: .state, value: .object([:]))
        try await client.saveConfig(configName: .settings, value: .object([:]))
        let controller = WindowController(client: client, shareLook: looks.use)
        defer { controller.windows.forEach { $0.close() } }
        await controller.start(launchPath: nil)
        let main = try #require(controller.windows.first)
        let status = try await turnOn(main, controller.server)
        for isInDock in [false, true] {
            if isInDock {
                main.orderOut(nil)
            }
            let answer = try JSONDecoder().decode(Answer.self, from: await callTool("take_screenshot", [:], status))
            #expect(answer.result.isError != true, "\(answer)")
            let png = try #require(answer.result.content.compactMap(\.data).first.flatMap { Data(base64Encoded: $0) })
            let picture = try #require(NSBitmapImageRep(data: png))
            let size = try #require(main.contentView?.frame.size)
            #expect(picture.pixelsWide == Int(size.width * 2) && picture.pixelsHigh == Int(size.height * 2))
            #expect(colors(of: picture) > 1)
        }

        await controller.open(.nothing, from: main)
        #expect(controller.windows.count == 2)
        let second = try #require(controller.windows.last)
        #expect(await eventually { second.settings.isLoaded })
        main.close()
        second.settings.set(Preferences.mcpEnabled, to: false)
        #expect(await eventually { controller.server.status?.running == false })
        second.settings.set(Preferences.mcpTools, to: [:])
        await second.saveSettings()
        await controller.server.finish()
    }

    @Test("tools open, type, undo and click in a window behind others, and only a debug build can type")
    func toolsOfTheWindow() async throws {
        let client = try AppCore.client()
        try await client.saveConfig(configName: .state, value: .object([:]))
        try await client.saveConfig(configName: .settings, value: .object([:]))
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("wörk 日本 \(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let lines = (1...3000).map { "line \($0)" }.joined(separator: "\n")
        try Data(lines.utf8).write(to: folder.appendingPathComponent("long.txt"))
        let controller = WindowController(client: client, shareLook: looks.use)
        defer { controller.windows.forEach { $0.close() } }
        await controller.start(launchPath: folder.path)
        let main = try #require(controller.windows.first)
        let status = try await turnOn(main, controller.server)
        #expect(await eventually { main.store.folders.count == 1 })
        let root = try #require(main.store.folders.first?.root)

        func call(_ name: String, _ arguments: [String: Any] = [:]) async throws -> Answer.Result {
            try JSONDecoder().decode(Answer.self, from: await callTool(name, arguments, status)).result
        }
        let opened = try await call("open_file", ["filePath": "\(root)/long.txt", "line": 2500])
        #expect(opened.isError != true, "\(opened)")
        let editor = try #require(main.texts.editor(of: "\(root)/long.txt"))
        #expect(editor.place.line == 2500 && editor.panes.values.contains { $0.hasKeyboard })
        let names = MainWindow.toolList.map(\.name)
        #if DEBUG
        #expect(names.contains("test_type"))
        _ = try await call("test_type", ["text": "é "])
        #expect(main.tabs.all.first?.isDirty == true)
        _ = try await call("run_menu_command", ["action": "edit.undo"])
        #expect(await eventually { main.tabs.all.first?.isDirty == false })
        #else
        #expect(!names.contains { $0.hasPrefix("test_") })
        #endif
        main.isShortcutsOpen = true
        #expect(try await call("run_menu_command", ["action": "file.newFile"]).isError == true)
        #expect(try await call("close_dialog").isError != true && !main.isShortcutsOpen)
        main.settings.set(Preferences.mcpEnabled, to: false)
        #expect(await eventually { controller.server.status?.running == false })
        await main.saveSettings()
    }

    @Test("a clone that a tool made opens in the window, or beside its folders")
    func clones() async throws {
        let client = try AppCore.client()
        try await client.saveConfig(configName: .state, value: .object([:]))
        try await client.saveConfig(configName: .settings, value: .object([:]))
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("klön 日本 \(UUID().uuidString)")
        let source = folder.appendingPathComponent("source")
        try FileManager.default.createDirectory(at: source, withIntermediateDirectories: true)
        let made = try await client.initRepository(folderPath: source.path)
        let controller = WindowController(client: client, shareLook: looks.use)
        defer { controller.windows.forEach { $0.close() } }
        await controller.start(launchPath: nil)
        let main = try #require(controller.windows.first)
        let status = try await turnOn(main, controller.server)
        for (name, mode, count) in [("one", "window", 1), ("two é", "workspace", 2)] {
            let arguments = ["url": made.root, "parentPath": folder.path, "folderName": name, "open": mode]
            let answer = try JSONDecoder().decode(
                Answer.self, from: await callTool("clone_repository", arguments, status))
            #expect(answer.result.isError != true, "\(answer)")
            #expect(await eventually { main.store.folders.count == count && main.store.folders.last?.name == name })
        }
        main.settings.set(Preferences.mcpEnabled, to: false)
        #expect(await eventually { controller.server.status?.running == false })
        await main.saveSettings()
    }

    /// How many colors a few places of a picture have.
    private func colors(of picture: NSBitmapImageRep) -> Int {
        var found: Set<String> = []
        for x in stride(from: 1, to: picture.pixelsWide, by: 40) {
            for y in stride(from: 1, to: picture.pixelsHigh, by: 40) {
                found.insert(picture.colorAt(x: x, y: y)?.description ?? "none")
            }
        }
        return found.count
    }
}
