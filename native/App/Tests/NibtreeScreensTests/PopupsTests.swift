import AppKit
import NibtreeKit
import Testing

@testable import NibtreeScreens

/// The popups that search, in a window. Their rules are tested in the kit. No key and no click is sent.
@MainActor
@Suite("Popups in a window", .serialized, .timeLimit(.minutes(2)))
struct PopupsTests {
    private func wait(until isDone: () -> Bool) async throws {
        for _ in 0..<500 where !isDone() {
            try await Task.sleep(for: .milliseconds(10))
        }
        #expect(isDone())
    }

    private func openWindow() async throws -> MainWindow {
        let found = #"{"items":[{"path":"/x/a.ts","root":"/x","relativePath":"a.ts","indices":[0],"score":1}],"#
            + #""matched":1,"indexed":1,"done":true,"truncated":false,"line":null,"column":null}"#
        let client = CoreClient(
            transport: AnsweringCore([
                "open_workspace": #"{"root":"/x","name":"x","repos":[]}"#, "file_search_query": found,
                "file_search_open": #"{"indexed":1,"done":true,"truncated":false}"#,
            ]))
        try client.start()
        let window = MainWindow(
            named: "Popups", client: client, windowLabel: "popups \(UUID().uuidString)", isPicture: true)
        window.orderFrontRegardless()
        await window.store.open(folderPath: "/x")
        return window
    }

    @Test("each command opens its popup, which the tools know and the menu waits for")
    func commands() async throws {
        let window = try await openWindow()
        defer { window.close() }
        let popups: [(CommandId, String)] = [
            (.editGoToFile, "quickOpen"), (.viewCommandPalette, "quickOpen"), (.editSearchEverywhere, "fileSearch"),
            (.searchFiles, "fileSearch"), (.editRecentFiles, "recentFiles"), (.editGoToClass, "fileSearch"),
            (.editGoToSymbol, "fileSearch"), (.editFindInFiles, "fileSearch"), (.editReplaceInFiles, "fileSearch"),
        ]
        for (command, kind) in popups {
            window.commands.run(command)
            #expect(window.popups.current?.kind == kind)
            #expect(window.isDialogOpen)
            try await wait { window.popups.isDrawn }
            window.popups.close()
            #expect(!window.isDialogOpen)
            try await wait { !window.popups.isDrawn }
        }
    }

    @Test("a file is found and shown, and none opens over the Shortcuts window")
    func search() async throws {
        let window = try await openWindow()
        defer { window.close() }
        #expect(window.popups.open(.fileSearch, typing: "a"))
        try await wait { window.popups.shownWords == ["a.ts"] }
        #expect(window.wordsOverShell.contains("a.ts"))
        window.popups.close()
        window.isShortcutsOpen = true
        window.commands.run(.editGoToFile)
        #expect(window.popups.current == nil)
    }

    @Test("Replace in Files shows its field")
    func replace() async throws {
        let window = try await openWindow()
        defer { window.close() }
        window.commands.run(.editReplaceInFiles)
        guard case .searchEverywhere(let popup)? = window.popups.current else {
            Issue.record("Search Everywhere is not open")
            return
        }
        #expect(popup.tab == .text && popup.isReplaceOpen && !popup.canReplace)
        popup.toggleReplace()
        #expect(!popup.isReplaceOpen)
    }

    @Test("Replace in Files of one window knows what is not saved in the others")
    func unsaved() async throws {
        let windows = #"[{"label":"main","open":{"folderPaths":[],"workspaceFile":null},"position":null,"size":null},"#
            + #"{"label":"other","open":{"folderPaths":[],"workspaceFile":null},"position":null,"size":null}]"#
        let client = CoreClient(
            transport: AnsweringCore([
                "native_window_restore": windows, "open_workspace": #"{"root":"/x","name":"x","repos":[]}"#,
            ]))
        try client.start()
        let controller = WindowController(client: client, shareLook: { _ in })
        defer { controller.windows.forEach { $0.close() } }
        await controller.start(launchPath: nil)
        let first = try #require(controller.window(labeled: "main"))
        let other = try #require(controller.window(labeled: "other"))
        #expect(first.popups.replace.unsavedPaths() == [])
        await other.store.open(folderPath: "/x")
        other.tabs.openFile("/x/a.ts", pin: true)
        other.tabs.setDirty("/x/a.ts", true)
        #expect(first.popups.replace.unsavedPaths() == ["/x/a.ts"])
    }
}
