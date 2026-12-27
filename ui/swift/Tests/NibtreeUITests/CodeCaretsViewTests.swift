import AppKit
import NibtreeCode
import Testing

@testable import NibtreeUI

/// Several carets in the macOS text view: every way in goes through all of them, as one step to undo.
@Suite("Code carets in a view", .serialized)
@MainActor
struct CodeCaretsViewTests {
    private func view(_ words: String, _ places: Int...) -> NCodeEditorText {
        let text = NCodeEditorText()
        text.load(words)
        text.select(NCodeCarets(places.map { NCodeCaret($0) }))
        return text
    }

    private func heads(_ text: NCodeEditorText) -> [Int] { text.carets.all.map(\.head) }

    private let nowhere = NSRange(location: NSNotFound, length: 0)

    @Test("letters, an accent and an emoji go to every caret, and one Undo takes them back")
    func typing() {
        let text = view("a\nb\nc", 1, 3, 5)
        for letter in ["x", "é", "🌳"] {
            text.insertText(letter, replacementRange: nowhere)
        }
        #expect(text.string == "axé🌳\nbxé🌳\ncxé🌳")
        #expect(heads(text) == [5, 11, 17])
        text.undo(nil)
        #expect(text.string == "a\nb\nc")
        #expect(heads(text) == [1, 3, 5])
        text.redo(nil)
        #expect(text.string == "axé🌳\nbxé🌳\ncxé🌳")
        #expect(heads(text) == [5, 11, 17])
    }

    @Test("Backspace, Delete and a word go at every caret")
    func deleting() {
        let text = view("one 🌳\ntwo é", 6, 12)
        text.doCommand(by: #selector(NSResponder.deleteBackward(_:)))
        #expect(text.string == "one \ntwo ")
        text.doCommand(by: #selector(NSResponder.deleteWordBackward(_:)))
        #expect(text.string == "\n")
        text.undo(nil)
        #expect(text.string == "one 🌳\ntwo é")
        text.select(NCodeCarets([NCodeCaret(0), NCodeCaret(7)]))
        text.doCommand(by: #selector(NSResponder.deleteForward(_:)))
        #expect(text.string == "ne 🌳\nwo é")
    }

    @Test("Return and Tab at every caret")
    func returnAndTab() {
        let text = view("  a\n  b", 3, 7)
        text.doCommand(by: #selector(NSResponder.insertNewline(_:)))
        #expect(text.string == "  a\n  \n  b\n  ")
        text.doCommand(by: #selector(NSResponder.insertTab(_:)))
        #expect(text.string == "  a\n    \n  b\n    ")
    }

    @Test("they move together, by letters and words, with Shift from where each began")
    func moving() {
        let text = view("one two\nthree four", 0, 8)
        text.doCommand(by: #selector(NSResponder.moveWordRight(_:)))
        #expect(heads(text) == [3, 13])
        text.doCommand(by: #selector(NSResponder.moveRightAndModifySelection(_:)))
        text.doCommand(by: #selector(NSResponder.moveRightAndModifySelection(_:)))
        text.doCommand(by: #selector(NSResponder.moveLeftAndModifySelection(_:)))
        #expect(text.carets.all.map(\.range) == [3..<4, 13..<14])
        #expect(text.simplify() && text.carets.isSingle)
    }

    @Test("up and down come back to their column after a short line")
    func columns() {
        let text = view("abcdef\nab\nabcdef\nab", 5, 8)
        text.doCommand(by: #selector(NSResponder.moveDown(_:)))
        #expect(heads(text) == [9, 11])
        text.doCommand(by: #selector(NSResponder.moveDown(_:)))
        #expect(heads(text) == [15, 18])
        text.doCommand(by: #selector(NSResponder.moveUp(_:)))
        text.doCommand(by: #selector(NSResponder.moveUp(_:)))
        #expect(heads(text) == [5, 8])
    }

    @Test("Page Down and Page Up move all of them")
    func pages() throws {
        // As in the app: the view is as tall as its text, and a page is what its scroll view shows.
        let pane = NCodePane(of: NCodeDocument(String(repeating: "abc\n", count: 100)))
        defer { pane.close() }
        pane.view.frame = CGRect(x: 0, y: 0, width: 200, height: 100)
        pane.view.layoutSubtreeIfNeeded()
        let text = pane.code
        let (down, up) = (#selector(NSResponder.scrollPageDown(_:)), #selector(NSResponder.scrollPageUp(_:)))
        // A scroll bar may take some of it.
        let height = try #require(text.enclosingScrollView).contentView.bounds.height
        let rows = Int((height - 5) / NCodeEditorLook.line.height)
        for start in [1, 201] {
            text.select(NCodeCarets([NCodeCaret(start), NCodeCaret(start + 5)]))
            text.doCommand(by: down)
            #expect(heads(text) == [start + rows * 4, start + 5 + rows * 4])
            text.doCommand(by: up)
            #expect(heads(text) == [start, start + 5])
        }
        text.select(NCodeCarets(NCodeCaret(5)))
        text.doCommand(by: up)
        #expect(heads(text) == [0])
        text.select(NCodeCarets(NCodeCaret(399)))
        text.doCommand(by: down)
        #expect(heads(text) == [400])
    }

    @Test("what an input method commits goes to the others too, as one step")
    func composing() {
        let text = view("a\nb", 1, 3)
        text.setMarkedText("k", selectedRange: NSRange(location: 1, length: 0), replacementRange: nowhere)
        #expect(text.string == "ak\nb")
        text.insertText("か", replacementRange: nowhere)
        #expect(text.string == "aか\nbか")
        #expect(heads(text) == [2, 5])
        text.undo(nil)
        #expect(text.string == "a\nb")
        #expect(heads(text) == [1, 3])
    }

    @Test("copy, cut and paste, with as many lines as carets and without")
    func clipboard() {
        let general = NCodeEditorText.pasteboard
        defer { NCodeEditorText.pasteboard = general }
        NCodeEditorText.pasteboard = NSPasteboard(name: NSPasteboard.Name("nibtree test \(UUID().uuidString)"))
        let text = view("one\ntwo\nx\ny", 0)
        text.select(NCodeCarets([NCodeCaret(0..<3), NCodeCaret(4..<7)]))
        text.copy(nil)
        text.select(NCodeCarets([NCodeCaret(9), NCodeCaret(11)]))
        text.paste(nil)
        #expect(text.string == "one\ntwo\nxone\nytwo")
        text.select(NCodeCarets([NCodeCaret(0), NCodeCaret(4), NCodeCaret(12)]))
        text.paste(nil)
        #expect(text.string == "one\ntwoone\none\ntwotwo\nxoneone\ntwo\nytwo")
        text.undo(nil)
        // Without a selection the whole line, and its paste goes above.
        text.select(NCodeCarets(NCodeCaret(5)))
        text.cut(nil)
        #expect(text.string == "one\nxone\nytwo")
        text.paste(nil)
        #expect(text.string == "one\ntwo\nxone\nytwo")
        // Another text in the clipboard goes to the caret.
        NCodeEditorText.pasteboard.clearContents()
        NCodeEditorText.pasteboard.setString("1\r\n2", forType: .string)
        text.paste(nil)
        #expect(text.string.contains("1\n2"))
        #expect(!text.string.contains("\r"))
    }

    @Test("each pane keeps its own, and undo in one shows in the other")
    func panes() {
        let document = NCodeDocument("one\ntwo")
        let (left, right) = (NCodePane(of: document), NCodePane(of: document))
        left.code.select(NCodeCarets([NCodeCaret(3), NCodeCaret(7)]))
        right.code.select(NCodeCarets([NCodeCaret(0), NCodeCaret(4)]))
        right.code.insertText("é", replacementRange: nowhere)
        #expect(document.text == "éone\nétwo")
        #expect(left.carets.all.map(\.head) == [4, 9])
        left.run(.duplicate)
        #expect(document.text == "éone\néone\nétwo\nétwo")
        #expect(right.carets.all.map(\.head) == [1, 11])
        left.undo()
        left.undo()
        #expect(document.text == "one\ntwo")
        #expect(right.carets.all.map(\.head) == [0, 4])
        left.close()
        right.close()
    }

    @Test("a text that cannot be typed in stays, and still finds the next occurrence")
    func readOnly() {
        let document = NCodeDocument("cat cat")
        let pane = NCodePane(of: document)
        pane.code.isEditable = false
        for command in NCodeCommand.allCases where command != .nextOccurrence {
            pane.run(command)
        }
        #expect(document.text == "cat cat")
        pane.run(.nextOccurrence)
        pane.run(.nextOccurrence)
        #expect(pane.carets.all.count == 2)
        pane.close()
    }
}
