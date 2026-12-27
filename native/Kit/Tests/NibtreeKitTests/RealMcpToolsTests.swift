import Foundation
import Testing

@testable import NibtreeKit

/// The tools of a window through the real server, over HTTP, on files that the test makes. Commands that need AppKit
/// are tried in the tests of the app.
extension RealCoreTests {
    @MainActor
    private struct Agent {
        let tests: RealCoreTests
        let status: McpStatus

        /// The answer of a tool: its text, and whether it did what it was asked.
        func call(_ tool: String, _ arguments: [String: JSONValue] = [:]) async throws -> (ok: Bool, text: String) {
            let message = JSONValue.object([
                "jsonrpc": .string("2.0"), "id": .number(1), "method": .string("tools/call"),
                "params": .object(["name": .string(tool), "arguments": .object(arguments)]),
            ])
            let key = ["Authorization": "Bearer \(status.token ?? "")"]
            let answer = try await tests.post(try Samples.json(message), to: status, headers: key).answer
            let result = try CoreJSON.decode(JSONValue.self, from: Data(answer.utf8))["result"]
            guard case .array(let blocks)? = result?["content"] else {
                return (false, answer)
            }
            return (result?["isError"] != .bool(true), blocks.first?["text"]?.text ?? "")
        }
    }

    @MainActor
    @Test("each tool of a window once through the server, and links that lead out are refused")
    func windowTools() async throws {
        let client = try RealCore.client()
        let root = try await RealCore.newRepository(client)
        let outside = try await RealCore.newFolder(client)
        for name in ["a.ts", "b.ts"] {
            try RealCore.write("one\ntwo\n", to: "\(root)/\(name)")
        }
        try RealCore.write("secret", to: "\(outside)/secret.txt")
        let disk = FileManager.default
        try disk.createSymbolicLink(atPath: "\(root)/out", withDestinationPath: outside)
        try disk.createSymbolicLink(atPath: "\(root)/way", withDestinationPath: root)

        // The core only asks windows that it has in its book.
        try RealCore.removeSettings()
        let screens = [WindowBounds(x: 0, y: 0, width: 1440, height: 900)]
        let label = try #require(try await client.restoreWindows(screens: screens, launchFolder: false).first).label
        let store = WorkspaceStore(client: client, windowLabel: label, scanDelay: .milliseconds(200))
        let settings = SettingsStore(client: client, windowLabel: label)
        let tabs = TabsStore(workspace: store, settings: settings)
        let texts = FilesInEditor(tabs: tabs, makeText: PlainText.make)
        let files = FilesStore(workspace: store)
        tabs.serve(files)
        await settings.load()
        await store.open(folderPath: root)
        try await client.windowShown(WindowContent(folderPaths: [root]), title: "tools", window: label)
        try await client.windowFocused(label)
        let window = McpWindow(files: files, texts: texts, dialogs: WindowDialogs())
        var ran: [CommandId] = []
        window.has = { _ in true }
        window.run = { ran.append($0) }
        let bridge = McpBridge(window: window)
        let events = client.events(for: label)
        let hearing = Task {
            for await event in events {
                bridge.hear(event)
            }
        }
        try await client.mcpRegisterUiTools(McpTools.all.map(\.definition))
        let on = Dictionary(uniqueKeysWithValues: McpTools.all.map { ($0.name, true) })
        let status = try await client.mcpConfigure(
            enabled: true, cliEnabled: false, port: try HeldPort.free(), toolStates: on)
        let agent = Agent(tests: self, status: status)

        let calls: [(tool: String, arguments: [String: JSONValue])] = [
            ("get_app_state", [:]), ("list_menu_commands", [:]),
            ("run_menu_command", ["action": .string("view.themeDark")]), ("show_panel", ["panel": .string("files")]),
            ("close_dialog", [:]), ("set_active_repository", ["repoPath": .string(root)]),
            ("open_file", ["filePath": .string("\(root)/a.ts"), "line": .number(2)]), ("get_editor_text", [:]),
            ("get_editor_selection", [:]), ("save_file", [:]),
            ("create_file", ["filePath": .string("\(root)/new/é.ts")]),
            ("create_folder", ["folderPath": .string("\(root)/lib")]),
            ("rename_path", ["entryPath": .string("\(root)/a.ts"), "newName": .string("ä 日本.ts")]),
            ("copy_paths", ["paths": .texts(["\(root)/b.ts"]), "targetFolder": .string(root)]),
            ("move_paths", ["paths": .texts(["\(root)/ä 日本.ts"]), "targetFolder": .string("\(root)/lib")]),
            ("close_tab", ["tabPath": .string("\(root)/new/é.ts")]),
        ]
        for (tool, arguments) in calls {
            let answer = try await agent.call(tool, arguments)
            #expect(answer.ok, "\(tool): \(answer.text)")
        }
        #expect(ran == [.viewThemeDark])
        #expect(tabs.all.map(\.path) == ["\(root)/lib/ä 日本.ts"])
        #expect(Set(calls.map(\.tool)).union(["trash_paths"]) == Set(McpTools.all.map(\.name)))

        // Through a link inside the folder it is the same file, and its unsaved text is found.
        _ = try await agent.call("open_file", ["filePath": .string("\(root)/b.ts")])
        (texts.editor(of: "\(root)/b.ts")?.text as? PlainText)?.type("mine")
        let refused: [(String, [String: JSONValue], String)] = [
            ("trash_paths", ["paths": .texts(["\(root)/way/b.ts"])], "Save or revert b.ts first"),
            ("rename_path", ["entryPath": .string("\(root)/way/b.ts"), "newName": .string("c.ts")], "Save or revert"),
            ("open_file", ["filePath": .string("\(root)/out/secret.txt")], "Not inside an open workspace folder"),
            ("trash_paths", ["paths": .texts(["\(root)/out/secret.txt"])], "Not inside an open workspace folder"),
            ("trash_paths", ["paths": .texts(["\(root)/out"])], "Not inside an open workspace folder"),
            ("create_file", ["filePath": .string("\(root)/out/x.ts")], "Not inside an open workspace folder"),
            ("trash_paths", ["paths": .texts([root])], ""),
        ]
        for (tool, arguments, words) in refused {
            let answer = try await agent.call(tool, arguments)
            #expect(!answer.ok && answer.text.hasPrefix(words), "\(tool): \(answer.text)")
        }
        #expect(disk.fileExists(atPath: "\(root)/b.ts") && disk.fileExists(atPath: "\(outside)/secret.txt"))
        #if os(Linux)
        // Not on a Mac, where it would be the Trash of whoever runs the tests.
        let trashed = try await agent.call("trash_paths", ["paths": .texts(["\(root)/lib"])])
        #expect(trashed.ok, "\(trashed.text)")
        #expect(!disk.fileExists(atPath: "\(root)/lib") && tabs.all.map(\.path) == ["\(root)/b.ts"])
        #endif

        bridge.close()
        store.close()
        await settings.close()
        try await client.windowClosed(label)
        client.releaseWindow(label)
        await hearing.value
        try await client.mcpRegisterUiTools([])
        try await turnOff(client)
        try RealCore.removeSettings()
    }
}
