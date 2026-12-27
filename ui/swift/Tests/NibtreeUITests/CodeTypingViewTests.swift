import AppKit
import NibtreeCode
import Testing

@testable import NibtreeUI

/// What the macOS text view does by itself while somebody types, in two panes of one text.
@Suite("Code typing in a view", .serialized)
@MainActor
struct CodeTypingViewTests {
    private let nowhere = NSRange(location: NSNotFound, length: 0)

    private func panes(_ words: String, _ language: NCodeLanguage = .ts) -> (left: NCodePane, right: NCodePane) {
        let document = NCodeDocument(words)
        document.store.language = language
        let panes = (left: NCodePane(of: document), right: NCodePane(of: document))
        for pane in [panes.left, panes.right] {
            pane.aids = NCodeAids(closesBrackets: true, matchesBrackets: true, indentsOnInput: true)
        }
        return panes
    }

    private func type(_ words: String, in pane: NCodePane) {
        for letter in words {
            pane.code.insertText(String(letter), replacementRange: nowhere)
        }
    }

    @Test("brackets close in one pane, the other keeps its caret, and Undo and Redo give the exact text")
    func brackets() {
        let (left, right) = panes("a\nb")
        defer { [left, right].forEach { $0.close() } }
        left.selection = 1..<1
        right.selection = 3..<3
        type("(1)", in: left)
        #expect(left.document.text == "a(1)\nb")
        #expect(left.selection == 4..<4 && right.selection == 6..<6)
        left.undo()
        #expect(left.document.text == "a\nb")
        #expect(left.selection == 1..<1 && right.selection == 3..<3)
        left.redo()
        #expect(left.document.text == "a(1)\nb" && left.selection == 4..<4)
        #expect(left.document.store.inks.count == left.document.length)
    }

    @Test("a closer that nobody typed is gone over only on its line")
    func forgotten() {
        let (left, right) = panes("\nb")
        defer { [left, right].forEach { $0.close() } }
        type("(", in: left)
        left.selection = 3..<3
        left.selection = 1..<1
        type(")", in: left)
        #expect(left.document.text == "())\nb")
        type("(", in: right)
        #expect(right.document.text.hasSuffix("())\nb"))
    }

    @Test("Backspace takes a pair, and an indented closer is one step with its letter")
    func pairAndIndent() {
        let (left, right) = panes("a {\n  b\n  ")
        defer { [left, right].forEach { $0.close() } }
        left.selection = 10..<10
        type("(", in: left)
        #expect(left.document.text == "a {\n  b\n  ()")
        left.code.doCommand(by: #selector(NSResponder.deleteBackward(_:)))
        #expect(left.document.text == "a {\n  b\n  ")
        left.document.store.history.close()
        type("}", in: left)
        #expect(left.document.text == "a {\n  b\n}" && left.selection == 9..<9)
        left.undo()
        #expect(left.document.text == "a {\n  b\n  " && left.selection == 10..<10)
    }

    @Test("without the settings a bracket is a letter")
    func off() {
        let (left, right) = panes("")
        defer { [left, right].forEach { $0.close() } }
        left.aids = NCodeAids()
        type("([", in: left)
        #expect(left.document.text == "([")
    }

    @Test("edits taken together are one step")
    func together() {
        let (left, right) = panes("ab cd")
        defer { [left, right].forEach { $0.close() } }
        left.document.store.asOneStep {
            left.code.insertText("ab", replacementRange: NSRange(location: 5, length: 0))
            left.code.insertText("", replacementRange: NSRange(location: 0, length: 2))
        }
        #expect(left.document.text == " cdab")
        left.undo()
        #expect(left.document.text == "ab cd")
    }

    @Test("composing that is given up leaves nothing to undo")
    func givenUp() {
        let (left, right) = panes("a")
        defer { [left, right].forEach { $0.close() } }
        left.selection = 1..<1
        let caret = NSRange(location: 1, length: 0)
        left.code.setMarkedText("k", selectedRange: caret, replacementRange: nowhere)
        left.code.setMarkedText("", selectedRange: NSRange(location: 0, length: 0), replacementRange: nowhere)
        #expect(left.document.text == "a")
        #expect(left.document.store.history.done.isEmpty)
    }
}
