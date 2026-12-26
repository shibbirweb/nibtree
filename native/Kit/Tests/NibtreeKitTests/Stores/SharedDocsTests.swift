import Testing

@testable import NibtreeKit

/// One file in two groups is one text, with a view for each (`sharedDocs.test.ts`): what the current app sends from one
/// view to the other cannot be apart here.
@MainActor
@Suite("Shared texts", .timeLimit(.minutes(2)))
struct SharedDocsTests {
    /// a.ts in two groups, the second one focused.
    private func split(_ window: TextsPlayer) async throws -> (text: PlainText, left: PlainPane, right: PlainPane) {
        let text = try await window.open("a.ts")
        window.tabs.split("/w/a.ts", .right)
        let editor = try #require(window.texts.editor(of: "/w/a.ts"))
        let left = try #require(editor.panes[0] as? PlainPane)
        let right = try #require(editor.panes[1] as? PlainPane)
        return (text, left, right)
    }

    @Test("both views show an edit, the unsaved mark and a save, which writes once")
    func edits() async throws {
        let window = try await TextsPlayer()
        defer { window.stop() }
        let (text, left, right) = try await split(window)
        #expect(window.texts.editor(of: "/w/a.ts")?.text === text)
        #expect(right.hasKeyboard && !left.hasKeyboard)
        left.caret = 0
        right.caret = 4
        text.apply([TextChange(from: 0, to: 0, insert: "new\n")])
        #expect(left.caret == 0 && right.caret == 8)
        #expect(window.window.strips == ["a!", "a!"])
        await window.texts.save()
        #expect(window.onDisk("a.ts") == "new\none\ntwo\n")
        #expect(window.player.commands.filter { $0 == "write_worktree_file" }.count == 1)
        #expect(window.window.strips == ["a", "a"])
        text.undo()
        #expect(window.window.strips == ["a!", "a!"])
    }

    @Test("an auto save leaves the lines of both carets alone")
    func carets() async throws {
        let window = try await TextsPlayer { $0.set(Preferences.trimTrailingWhitespace, to: true) }
        defer { window.stop() }
        window.player.disk["/w/a.ts"] = DiskText(text: "one \ntwo \nsix \n")
        let (text, left, right) = try await split(window)
        (left.caret, right.caret) = (4, 9)
        text.apply([TextChange(from: 15, to: 15, insert: "x")])
        #expect(try await window.file("a.ts").save(isQuiet: true, isAuto: true))
        #expect(window.onDisk("a.ts") == "one \ntwo \nsix\nx")
    }

    @Test("a tab in two groups closes in one without a question, and asks in the last one")
    func closing() async throws {
        let window = try await TextsPlayer()
        defer { window.stop() }
        let (text, left, _) = try await split(window)
        text.apply([TextChange(from: 0, to: 0, insert: "x")])
        await window.tabs.close(["/w/a.ts"], in: 1)
        #expect(window.window.dialogs.active == nil)
        #expect(window.window.strips == ["a!"])
        #expect(window.texts.editor(of: "/w/a.ts")?.text === text)
        // The view that closed had the keyboard: the one that is left has it now.
        #expect(text.panes.count == 1 && left.hasKeyboard)
        window.tabs.split("/w/a.ts", .down)
        #expect(await window.tabs.closeGroup(0))
        #expect(window.window.strips == ["a!"])
        async let last = window.tabs.close(["/w/a.ts"])
        #expect(await window.answer(false)?.contains("a.ts has unsaved changes") == true)
        #expect(await !last)
        #expect(window.texts.editor(of: "/w/a.ts")?.text?.text == "xone\ntwo\n")
    }

    @Test("Close Group asks about the edits that no other group shows")
    func closeGroup() async throws {
        let window = try await TextsPlayer()
        defer { window.stop() }
        let (text, _, _) = try await split(window)
        text.type("shared")
        try await window.open("b.ts").type("alone")
        #expect(window.window.strips == ["a!", "a! b!"])
        async let kept = window.tabs.closeGroup(1)
        #expect(await window.answer(false) == "b.ts has unsaved changes. Close it and discard them?")
        #expect(await !kept)
        async let gone = window.tabs.closeGroup(1)
        await window.answer(true)
        #expect(await gone)
        #expect(window.window.strips == ["a!"])
        #expect(await !window.tabs.closeGroup(0))
    }

    @Test("a tab that moves keeps its text, its mark, Undo, the caret and the scroll place, and the keyboard")
    func moves() async throws {
        let window = try await TextsPlayer()
        defer { window.stop() }
        try await window.open("b.ts")
        let text = try await window.open("a.ts")
        text.apply([TextChange(from: 0, to: 0, insert: "x")])
        (text.caret, text.topLine) = (6, 1.25)
        window.tabs.moveToOtherGroup("/w/a.ts", from: 0)
        #expect(window.window.strips == ["b", "a!"])
        let editor = try #require(window.texts.editor(of: "/w/a.ts"))
        #expect(editor.text === text)
        #expect(editor.panes.keys.sorted() == [1])
        let pane = try #require(editor.panes[1] as? PlainPane)
        #expect(pane.caret == 6 && pane.topLine == 1.25)
        #expect(pane.hasKeyboard)
        #expect(editor.place.text == "Ln 2, Col 2")
        text.undo()
        #expect(window.window.strips == ["b", "a"])
        window.tabs.moveToOtherGroup("/w/a.ts", from: 1)
        #expect(window.window.strips == ["b a"])
    }

    @Test("the group with the keyboard is the focused one, and the status bar and the saved place are its own")
    func keyboard() async throws {
        let window = try await TextsPlayer()
        defer { window.stop() }
        let (_, left, right) = try await split(window)
        let editor = try #require(window.texts.editor(of: "/w/a.ts"))
        right.caret = 5
        editor.moved(right)
        #expect(editor.place.text == "Ln 2, Col 2")
        left.caret = 1
        editor.moved(left)
        #expect(editor.place.line == 2)
        left.focus()
        #expect(window.tabs.groups.focusedIndex == 0)
        #expect(editor.place.text == "Ln 1, Col 2")
        window.tabs.focusGroup(at: 1)
        #expect(right.hasKeyboard)
        window.tabs.saveNow()
        let saved = window.window.settings.state.openTabs["/w"]
        #expect(saved?.groups.map { $0.tabs[0].position?.line } == [1, 1])
        #expect(saved?.focused == 1)
        window.tabs.stepGroup(1)
        #expect(left.hasKeyboard)
        window.tabs.stepGroup(-1)
        #expect(right.hasKeyboard)
    }

    @Test("a click on a tab of another group takes the keyboard there; a group without a text gives it to its strip")
    func strips() async throws {
        let window = try await TextsPlayer()
        defer { window.stop() }
        var strips: [Int] = []
        window.texts.focusStrip = { strips.append($0) }
        window.player.disk["/w/c.ts"] = DiskText(text: "", isBinary: true)
        let (_, left, right) = try await split(window)
        window.tabs.activate("/w/a.ts", in: 0)
        #expect(left.hasKeyboard)
        window.tabs.activate("/w/a.ts", in: 1)
        #expect(right.hasKeyboard)
        window.tabs.openFile("/w/c.ts", pin: true)
        #expect(await eventually { window.texts.file(at: "/w/c.ts")?.details != nil })
        window.tabs.focusGroup(at: 0)
        #expect(strips.isEmpty)
        window.tabs.focusGroup(at: 1)
        #expect(strips.last == 1)
    }

    @Test("a change on disk shows in every group; Open to the Side reads files in the next one")
    func disk() async throws {
        let window = try await TextsPlayer()
        defer { window.stop() }
        try await window.open("a.ts")
        window.tabs.openToSide(["/w/b.ts", "/w/a.ts"])
        #expect(window.window.strips == ["a", "b a"])
        window.tabs.activate("/w/b.ts", in: 1)
        let (first, second) = (try await window.text(of: "/w/a.ts"), try await window.text(of: "/w/b.ts"))
        window.player.write("1\n", to: "/w/a.ts")
        window.player.write("2\n", to: "/w/b.ts")
        try window.touch()
        #expect(await eventually { first.text == "1\n" && second.text == "2\n" })
    }

    @Test("Split editor off makes one group and asks nothing, also with unsaved text; the commands do nothing then")
    func turnedOff() async throws {
        let window = try await TextsPlayer()
        defer { window.stop() }
        let (text, _, _) = try await split(window)
        try await window.open("b.ts").type("x")
        window.window.settings.set(Preferences.splitEditor, to: false)
        #expect(await eventually { window.window.strips == ["a b!"] })
        #expect(window.window.dialogs.active == nil)
        #expect(text.panes.count == 1)
        window.tabs.split("/w/a.ts", .right)
        window.tabs.focusGroup(at: 1)
        window.tabs.moveToOtherGroup("/w/a.ts", from: 0)
        #expect(window.window.strips == ["a b!"])
        var inputs = MenuInputs()
        inputs.read(window.tabs)
        #expect(!inputs.groups.isEnabled && !inputs.groups.canSplit)
        window.window.settings.set(Preferences.splitEditor, to: true)
        window.tabs.focusGroup(at: 1)
        #expect(window.window.strips == ["a b!", "b!"])
        inputs.read(window.tabs)
        #expect(inputs.groups.count == 2 && inputs.groups.focusedIndex == 1 && inputs.groups.canSplit)
    }
}
