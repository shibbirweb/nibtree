import Testing

@testable import NibtreeKit

/// The bridge, and the tools of the window and its editors, over a core that the test plays.
@MainActor
@Suite("Tools of a window", .timeLimit(.minutes(2)))
struct McpBridgeTests {
    /// A tool that ends when its window closes, or never.
    private let slow = McpTool("slow", "Slow", in: "App", .reads, "Waits.") { _, _ in
        try await Task.sleep(for: .seconds(600))
        return .null
    }

    @Test("every call is answered once: a tool nobody knows, one that is slow, and a window that closes")
    func answers() async throws {
        let player = try await ToolsPlayer(extra: [slow])
        defer { player.stop() }
        #expect(try await player.refusal("inspect_layout") == "Unknown UI tool \"inspect_layout\"")
        let waiting = try player.send("slow")
        #expect(try await player.call("get_app_state").ok, "a slow tool holds up the next one")
        #expect(try await player.answerCount(waiting) == 0)
        player.bridge.close()
        #expect(try await player.answer(to: waiting) == McpUiResult(ok: false, text: "The window closed"))
        #expect(try await player.refusal("get_app_state") == "The window closed")
        #expect(try await player.answerCount(waiting) == 1)
    }

    @Test("of a call for all windows only the first one hears")
    func forAll() async throws {
        let player = try await ToolsPlayer()
        defer { player.stop() }
        player.tools.isFirst = { false }
        let ignored = try player.send("get_app_state", isForAll: true)
        #expect(try await player.answerCount(ignored) == 0)
        #expect(try await player.call("get_app_state").ok)
        player.tools.isFirst = { true }
        #expect(try await player.answer(to: player.send("get_app_state", isForAll: true)).ok)
    }

    @Test("the state of the app")
    func state() async throws {
        let player = try await ToolsPlayer(["/w", "/v"])
        defer { player.stop() }
        try await player.window.open("a.ts").type("new")
        #expect(await eventually { player.player.store.activeStatus != nil })
        let state = try #require(try await player.call("get_app_state").structured)
        #expect(state["tabOnScreen"] == .string("/w/a.ts") && state["shownView"] == .string("file"))
        #expect(state["dialog"] == .null)
        guard case .array(let tabs)? = state["tabs"], case .array(let repositories)? = state["repositories"] else {
            Issue.record("no lists")
            return
        }
        #expect(tabs.first?["dirty"] == .bool(true) && tabs.first?["kind"] == .string("file"))
        #expect(repositories.map { $0["root"] } == [.string("/w"), .string("/v")])
        #expect(state["activeRepository"]?["root"] == .string("/w"))
        let next = try await player.call("set_active_repository", ["repoPath": .string("/v")])
        #expect(next.structured?["activeRepository"] == .string("/v"))
        #expect(
            try await player.refusal("set_active_repository", ["repoPath": .string("/x")])
                == "Not an open repository; get_app_state lists them under repositories")
    }

    @Test("a file opens at a line, and one that is not a text says what its tab shows")
    func opens() async throws {
        let player = try await ToolsPlayer()
        defer { player.stop() }
        let opened = try await player.call("open_file", ["filePath": .string("/w/a.ts"), "line": .number(2)])
        #expect(opened.structured?["line"] == .number(2) && opened.structured?["opened"] == .bool(true))
        #expect(try await player.window.text(of: "/w/a.ts").caret == 4)
        // Past the end it is the last line.
        let last = try await player.call("open_file", ["filePath": .string("/w/a.ts"), "line": .number(900)])
        #expect(last.structured?["line"] == .number(3))
        player.player.disk["/w/c.bin"] = DiskText(text: "x", isBinary: true)
        for (name, words) in [
            ("gone.ts", "This file no longer exists on disk."), ("c.bin", "Binary file (1 B), not shown."),
            ("d.png", FilesInEditor.mediaText),
        ] {
            #expect(
                try await player.refusal("open_file", ["filePath": .string("/w/\(name)")])
                    == "The file is not shown as text. Its tab says: \(words)")
        }
        // It is there again.
        player.player.write("back", to: "/w/gone.ts")
        #expect(try await player.call("open_file", ["filePath": .string("/w/gone.ts")]).ok)
        #expect(
            try await player.refusal("open_file", ["filePath": .string("/nowhere/x")])
                == "Not inside an open workspace folder: /nowhere/x")
    }

    @Test("the text and the selection of a tab, also of one that did not show")
    func looks() async throws {
        let player = try await ToolsPlayer()
        defer { player.stop() }
        #expect(
            try await player.refusal("get_editor_text")
                == "No file tab is on screen; pass filePath or open_file first")
        let text = try await player.window.open("a.ts")
        text.type("é🌳")
        let all = try #require(try await player.call("get_editor_text").structured)
        #expect(all["text"] == .string("one\ntwo\né🌳") && all["dirty"] == .bool(true))
        #expect(all["length"] == .number(11) && all["lines"] == .number(3) && all["truncated"] == .bool(false))
        let start = try #require(try await player.call("get_editor_text", ["maxChars": .number(3)]).structured)
        #expect(start["text"] == .string("one") && start["truncated"] == .bool(true))
        let selection = try #require(try await player.call("get_editor_selection").structured)
        guard case .array(let ranges)? = selection["ranges"] else {
            Issue.record("no ranges")
            return
        }
        #expect(ranges.first?["head"] == .object(["line": .number(3), "column": .number(4)]))
        #expect(
            try await player.refusal("get_editor_text", ["filePath": .string("/w/b.ts")])
                == "That file is not open in a tab; open it with open_file first")
    }

    @Test("closing a tab with unsaved text asks the user and returns at once")
    func closes() async throws {
        let player = try await ToolsPlayer()
        defer { player.stop() }
        try await player.window.open("a.ts")
        try await player.window.open("b.ts").type("new")
        let clean = try await player.call("close_tab", ["tabPath": .string("/w/a.ts")])
        #expect(clean.structured == .object(["tabPath": .string("/w/a.ts"), "closed": .bool(true)]))
        // Asked twice, there is still one question.
        for _ in 0..<2 {
            let asked = try await player.call("close_tab", ["tabPath": .string("/w/b.ts")])
            #expect(asked.structured?["asked"] == .bool(true) && asked.structured?["closed"] == .bool(false))
        }
        #expect(try await player.refusal("close_dialog").hasPrefix("The app is asking the user \"Unsaved Changes\""))
        #expect(
            try await player.refusal("run_menu_command", ["action": .string("view.themeDark")])
                == "A dialog is open in the app (question:confirm); it waits for the user or close_dialog")
        await player.window.answer(false)
        #expect(player.tools.dialog == nil)
        #expect(try await player.window.text(of: "/w/b.ts").text == "one\ntwo\nnew")
        #expect(
            try await player.refusal("close_tab", ["tabPath": .string("/w/a.ts")])
                == "No tab has that path; get_app_state lists the tabs")
    }

    @Test("a save writes; one over a file that changed on disk asks and returns at once")
    func saves() async throws {
        let player = try await ToolsPlayer()
        defer { player.stop() }
        let text = try await player.window.open("a.ts")
        #expect(try await player.call("save_file").structured?["note"] == .string("No unsaved edits"))
        text.type("new")
        #expect(try await player.call("save_file").structured?["saved"] == .bool(true))
        #expect(player.window.onDisk("a.ts")?.hasPrefix("one\ntwo\nnew") == true)
        text.type("mine")
        player.player.write("theirs", to: "/w/a.ts")
        let asked = try await player.call("save_file")
        #expect(asked.structured?["asked"] == .bool(true) && asked.structured?["saved"] == .bool(false))
        #expect(player.window.onDisk("a.ts") == "theirs")
        await player.window.answer(true)
        #expect(await eventually { player.window.onDisk("a.ts")?.contains("mine") == true })
    }

    @Test("panels, dialogs and menu commands")
    func window() async throws {
        let player = try await ToolsPlayer()
        defer { player.stop() }
        var ran: [CommandId] = []
        player.tools.has = { $0 != .viewWordWrap }
        player.tools.run = { ran.append($0) }
        let settings = player.tabs.settings
        _ = try await player.call("show_panel", ["panel": .string("files")])
        #expect(settings.state.panels.shown.contains(.files))
        _ = try await player.call("show_panel", ["panel": .string("files"), "visible": .bool(false)])
        #expect(!settings.state.panels.shown.contains(.files))
        #expect(
            try await player.refusal("show_panel", ["panel": .string("log")])
                == "\"panel\" must be one of: changes, files")
        #expect(try await player.call("run_menu_command", ["action": .string("view.themeDark")]).ok)
        #expect(await eventually { ran == [.viewThemeDark] })
        #expect(
            try await player.refusal("run_menu_command", ["action": .string("view.wordWrap")])
                .hasSuffix("is not available right now"))
        var isOpen = true
        player.tools.dialogOfApp = {
            isOpen ? McpWindow.Dialog(kind: "keyboardShortcuts", title: nil) { isOpen = false } : nil
        }
        #expect(try await player.call("close_dialog").structured == .object(["closed": .string("keyboardShortcuts")]))
        #expect(try await player.call("close_dialog").structured == .object(["closed": .null]))
    }
}
