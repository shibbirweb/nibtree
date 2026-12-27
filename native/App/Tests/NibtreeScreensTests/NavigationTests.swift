import AppKit
import NibtreeKit
import Testing

@testable import NibtreeScreens

/// The Navigation Bar and Back and Forward in a window. Their rules are tested in the kit. No key and no click is sent
/// to the app.
@MainActor
@Suite("Navigation in a window", .serialized, .timeLimit(.minutes(2)))
struct NavigationTests {
    private func wait(until isDone: () -> Bool) async throws {
        for _ in 0..<500 where !isDone() {
            try await Task.sleep(for: .milliseconds(10))
        }
        #expect(isDone())
    }

    private func openWindow() async throws -> MainWindow {
        let entry = #"{"name":"a.ts","isDir":false,"ignored":false,"isRepo":false}"#
        let client = CoreClient(
            transport: AnsweringCore([
                "open_workspace": #"{"root":"/x","name":"x","repos":[]}"#,
                "list_directories": #"[{"dirPath":"","stamp":"1","unchanged":false,"entries":["# + entry
                    + #"],"truncated":false,"error":null}]"#,
            ]))
        try client.start()
        let window = MainWindow(
            named: "Navigation", client: client, windowLabel: "navigation \(UUID().uuidString)", isPicture: true)
        window.orderFrontRegardless()
        await window.store.open(folderPath: "/x")
        return window
    }

    private func key(_ code: UInt16, _ typed: String, in window: NSWindow) throws -> NSEvent {
        try #require(
            NSEvent.keyEvent(
                with: .keyDown, location: .zero, modifierFlags: [], timestamp: 0, windowNumber: window.windowNumber,
                context: nil, characters: typed, charactersIgnoringModifiers: typed, isARepeat: false, keyCode: code))
    }

    @Test("the command opens the bar, no popup opens over it, and it closes")
    func bar() async throws {
        let window = try await openWindow()
        defer { window.close() }
        window.commands.run(.editNavigationBar)
        #expect(window.bar.isOpen && window.isDialogOpen)
        window.commands.run(.editGoToFile)
        #expect(window.popups.current == nil)
        try await wait { !window.bar.isOnItsWay && window.bar.shownWords == ["a.ts"] }
        #expect(window.wordsOverShell.contains("a.ts"))
        window.bar.close()
        #expect(!window.isDialogOpen)
        window.commands.run(.editGoToFile)
        try await wait { window.popups.isDrawn }
        window.commands.run(.editNavigationBar)
        #expect(!window.bar.isOpen)
    }

    @Test("a key before the bar is drawn waits, and one with nothing on its way does not")
    func earlyKeys() async throws {
        let window = try await openWindow()
        defer { window.close() }
        let letter = try key(0, "a", in: window)
        #expect(!window.chrome.earlyKeys.hold(letter))
        window.commands.run(.editNavigationBar)
        #expect(window.chrome.earlyKeys.hold(letter))
        // Without the bar they are for they go nowhere.
        window.bar.close()
        try await wait { !window.chrome.earlyKeys.hold(letter) }
    }
}
