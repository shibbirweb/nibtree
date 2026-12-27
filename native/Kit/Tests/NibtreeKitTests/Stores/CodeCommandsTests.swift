import Testing

@testable import NibtreeKit

/// The Code menu and Go to Line in the editor that has the keyboard.
@MainActor
@Suite("Code commands")
struct CodeCommandsTests {
    @Test("a command goes to the view with the keyboard, and the menu is only on then")
    func running() async throws {
        let player = try await TextsPlayer()
        defer { player.stop() }
        let text = try await player.open("a.ts")
        let isOn = { () -> Bool in
            var inputs = MenuInputs()
            inputs.folderCount = 1
            inputs.read(player.texts)
            return MenuState(inputs).isEnabled(.codeSortLines)
        }
        let pane = try #require(text.panes.first)
        text.keyboardGoesAway()
        #expect(!isOn())
        player.texts.run(.codeSortLines)
        #expect(pane.ran.isEmpty)
        pane.focus()
        #expect(isOn())
        player.texts.run(.codeSortLines)
        #expect(pane.ran == [.codeSortLines])
    }

    @Test("the commands of Find also run in the find bar, the others do not")
    func finding() async throws {
        let player = try await TextsPlayer()
        defer { player.stop() }
        let text = try await player.open("a.ts")
        let pane = try #require(text.panes.first)
        text.keyboardGoesAway()
        let state = { () -> MenuState in
            var inputs = MenuInputs()
            inputs.folderCount = 1
            inputs.read(player.texts)
            return MenuState(inputs)
        }
        #expect(!state().isEnabled(.editFindNext))
        pane.hasKeyboardInFind = true
        #expect(state().isEnabled(.editFindNext) && state().isEnabled(.editSelectAllOccurrences))
        #expect(!state().isEnabled(.codeSortLines) && !state().isEnabled(.codeGoToLine))
        player.texts.run(.editFindNext)
        player.texts.run(.codeSortLines)
        #expect(pane.ran == [.editFindNext])
        pane.focus()
        player.texts.run(.editFind)
        #expect(pane.ran == [.editFindNext, .editFind])
    }

    @Test("Go to Line starts at the caret, checks what is typed and goes there")
    func goToLine() async throws {
        let player = try await TextsPlayer()
        defer { player.stop() }
        let pane = try #require(try await player.open("a.ts").panes.first)
        pane.focus()
        pane.caret = 5
        let dialogs = player.window.dialogs
        let going = Task { await player.texts.goToLine() }
        _ = await eventually { dialogs.active != nil }
        let question = try #require(dialogs.active)
        guard case .prompt(let prompt) = question.kind else {
            Issue.record("another question")
            return
        }
        #expect(prompt.title == "Go to Line" && prompt.label == "Line[:column] (1-3)")
        #expect(prompt.initial == "2:2" && prompt.confirmLabel == "Go")
        #expect(prompt.validate("1:3") == nil)
        #expect(prompt.validate("x") == "Enter a line number, optionally with :column")
        dialogs.answer(question.id, with: .typed(PromptAnswer(text: "1:3")))
        await going.value
        #expect(pane.caret == 2)
        #expect(pane.hasKeyboard)
    }

    @Test("a line and a column, or nothing")
    func lineTargets() {
        func read(_ words: String, _ count: Int) -> [Int]? {
            LineTarget(words, lineCount: count).map { [$0.line, $0.column] }
        }
        #expect(read("12", 100) == [12, 1])
        #expect(read(" 12:7 ", 100) == [12, 7])
        #expect(read("12,7", 100) == [12, 7])
        #expect(read("12 : 7", 100) == [12, 7])
        #expect(read("500", 40) == [40, 1])
        #expect(read("0:0", 40) == [1, 1])
        for words in ["", " ", "abc", "3:", ":3", "-2", "1:2:3", "1 2", "99999999999999999999"] {
            #expect(read(words, 10) == nil, "\(words)")
        }
    }
}
