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
            (.searchFiles, "fileSearch"), (.editRecentFiles, "recentFiles"),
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
}
