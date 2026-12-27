import Testing

@testable import NibtreeKit

/// Who gets the keyboard when a file comes a while after someone picked it.
@Suite("The keyboard of a window", .serialized)
@MainActor
struct WindowKeyboardTests {
    private final class Field {}

    /// A window whose keyboard is in an editor, or in a field of the test.
    @MainActor
    private final class Desk {
        let window: TextsPlayer
        let popups: WindowPopups
        var field: Field?

        init() async throws {
            window = try await TextsPlayer()
            await window.texts.settings.load()
            popups = WindowPopups(texts: window.texts)
            window.texts.keyboard.isCovered = { [weak popups] in popups?.current != nil }
            window.texts.keyboard.holder = { [weak self] () -> AnyObject? in
                if let field = self?.field {
                    return field
                }
                return self?.window.texts.keyboardPane
            }
        }

        /// Picks "b.ts", which does not come yet.
        func pickSlowFile(at place: TextPlace? = nil) async throws {
            try await window.open("a.ts").panes.first?.focus()
            window.player.holdsAlso = ["read_worktree_file"]
            popups.open("/w/b.ts", at: place)
            #expect(await eventually { !self.window.player.held.isEmpty })
        }

        /// It comes now; its view.
        func answer() async throws -> PlainPane {
            window.player.holdsAlso = []
            window.player.held.forEach { window.player.answer($0) }
            let text = try await window.text(of: "/w/b.ts")
            #expect(await eventually { !text.panes.isEmpty })
            // Longer than an open looks for the view.
            try await Task.sleep(for: .milliseconds(100))
            return try #require(text.panes.first)
        }
    }

    @Test("a file that was picked has the keyboard when it comes, at its line")
    func usual() async throws {
        let desk = try await Desk()
        defer { desk.window.stop() }
        try await desk.pickSlowFile(at: TextPlace(line: 2))
        let pane = try await desk.answer()
        #expect(pane.hasKeyboard && pane.place.line == 2)
    }

    @Test("not while a second popup is open: it has it when that closes")
    func popup() async throws {
        let desk = try await Desk()
        defer { desk.window.stop() }
        try await desk.pickSlowFile(at: TextPlace(line: 2))
        desk.popups.openQuickOpen()
        #expect(desk.popups.current != nil)
        let pane = try await desk.answer()
        #expect(pane.focused == 0 && pane.place.line == 2)
        desk.popups.close()
        #expect(await eventually { pane.hasKeyboard })
    }

    @Test("nor one that opens to the side while the editor beside it had the keyboard")
    func side() async throws {
        let desk = try await Desk()
        defer { desk.window.stop() }
        try await desk.window.open("a.ts").panes.first?.focus()
        desk.window.player.holdsAlso = ["read_worktree_file"]
        desk.popups.open("/w/b.ts", at: nil, toSide: true)
        #expect(await eventually { !desk.window.player.held.isEmpty })
        desk.popups.openQuickOpen()
        #expect(try await desk.answer().focused == 0)
    }

    @Test("nor when someone clicked into a field meanwhile, but the caret goes to its line")
    func elsewhere() async throws {
        let desk = try await Desk()
        defer { desk.window.stop() }
        try await desk.pickSlowFile(at: TextPlace(line: 2))
        desk.field = Field()
        let pane = try await desk.answer()
        #expect(pane.focused == 0 && pane.place.line == 2)
        // A popup that opens and closes later does not change that.
        desk.popups.openQuickOpen()
        desk.popups.close()
        try await Task.sleep(for: .milliseconds(50))
        #expect(pane.focused == 0)
    }

    @Test("a command gives the keyboard back only until another popup opens")
    func command() async throws {
        let desk = try await Desk()
        defer { desk.window.stop() }
        let text = try await desk.window.open("a.ts")
        let pane = try #require(text.panes.first)
        text.keyboardGoesAway()
        desk.popups.openQuickOpen(":")
        desk.popups.close()
        let before = pane.focused
        desk.popups.go(to: TextPlace(line: 2))
        desk.popups.openQuickOpen()
        #expect(await eventually { pane.place.line == 2 })
        try await Task.sleep(for: .milliseconds(50))
        #expect(pane.focused == before && !pane.hasKeyboard)
    }
}
