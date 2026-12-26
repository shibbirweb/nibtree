import AppKit
import SwiftUI
import Testing

@testable import NibtreeUI

/// A text that outlives its editor.
@Suite("Code document", .serialized)
@MainActor
struct CodeDocumentTests {
    /// A window with an editor of a document, laid out.
    private func window(with document: NCodeDocument, height: CGFloat = 200) -> NSWindow {
        let host = NSHostingView(rootView: NCodeEditor(document: document, label: "Text"))
        host.sizingOptions = []
        host.frame = CGRect(x: 0, y: 0, width: 400, height: height)
        let window = NSWindow(contentRect: host.frame, styleMask: .borderless, backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentView = host
        host.layoutSubtreeIfNeeded()
        document.view.layoutSubtreeIfNeeded()
        return window
    }

    private func undo(_ document: NCodeDocument) {
        document.view.text.history.undo()
    }

    @Test("several edits are one step to undo, and only say that the text is another one")
    func edits() {
        let document = NCodeDocument("one  \r\ntwo\t\nthree")
        #expect(document.text == "one  \ntwo\t\nthree")
        var heard = 0
        document.onedit = { heard += 1 }
        document.make([NCodeDocument.Edit(3..<5, ""), NCodeDocument.Edit(9..<10, "")], selection: 5..<5)
        #expect(document.text == "one\ntwo\nthree")
        #expect(document.selection == 5..<5)
        #expect(heard == 1)
        #expect(document.isSame(as: "one\ntwo\nthree") && !document.isSame(as: "one\ntwo\nThree"))
        undo(document)
        #expect(document.text == "one  \ntwo\t\nthree")
        #expect(heard == 2)
        #expect(document.start(3) == "one" && document.start(100) == document.text)
    }

    @Test("two spellings of an accent are two texts")
    func spellings() {
        let document = NCodeDocument("e\u{301}🌳")
        #expect(document.length == 4)
        #expect(document.isSame(as: "e\u{301}🌳"))
        #expect(!document.isSame(as: "\u{E9}🌳"))
        #expect(!document.isSame(as: "\u{E9}x🌳"))
    }

    @Test("places are lines and columns from 0, and one past the end is the end")
    func places() {
        let document = NCodeDocument("one\n\nthree")
        #expect(document.lineCount == 3)
        let position = document.position(of: 6)
        #expect(position.line == 2 && position.column == 1)
        #expect(document.place(line: 2, column: 1) == 6)
        #expect(document.place(line: 0, column: 99) == 3)
        #expect(document.place(line: 1, column: 5) == 4)
        #expect(document.place(line: 99, column: 99) == 10)
        document.selection = 4..<99
        #expect(document.selection == 4..<10)
    }

    @Test("the lines are the same after any edit as when they are counted anew")
    func starts() {
        var units = Array("a\nbb\n\nccc".utf16)
        var starts = NCodeStarts.edited([0], replacing: 0..<0, with: units)
        var seed = 7
        func next(_ limit: Int) -> Int {
            seed = (seed * 1_103_515_245 + 12345) % 2_147_483_648
            return seed % limit
        }
        for _ in 0..<500 {
            let low = next(units.count + 1)
            let old = low..<(low + next(units.count - low + 1) / 3)
            let new = (0..<next(5)).map { _ -> UInt16 in next(3) == 0 ? 10 : 97 }
            starts = NCodeStarts.edited(starts, replacing: old, with: new)
            units.replaceSubrange(old, with: new)
            #expect(starts == [0] + units.indices.filter { units[$0] == 10 }.map { $0 + 1 })
        }
    }

    @Test("the view, the caret and undo are there again in the next editor")
    func outlives() async throws {
        let lines = (0..<4000).map { "line \($0)" }.joined(separator: "\n")
        let document = NCodeDocument(lines)
        document.show(top: 1500.5)
        #expect(document.topLine == 1500.5)
        let first = window(with: document)
        try await Task.sleep(for: .milliseconds(100))
        let top = try #require(document.topLine)
        #expect(abs(top - 1500.5) < 0.1)
        #expect(!document.isAtEnd)
        let height = NCodeEditorLook.line.height
        let scrolled = document.view.text.visibleRect.minY
        #expect(abs(scrolled - (NCodeEditorLook.paddingY + 1500.5 * height)) < 1)
        let caret = document.place(line: 1503, column: 4)
        document.make([NCodeDocument.Edit(caret..<caret, "!")], selection: (caret + 1)..<(caret + 1))
        first.contentView = NSView()
        first.close()
        #expect(document.view.window == nil)
        #expect(abs((document.topLine ?? 0) - 1500.5) < 0.1)

        let second = window(with: document)
        defer { second.close() }
        try await Task.sleep(for: .milliseconds(100))
        #expect(document.view.window === second)
        #expect(abs((document.topLine ?? 0) - 1500.5) < 0.1)
        #expect(document.head == caret + 1)
        undo(document)
        #expect(document.isSame(as: lines))
        document.showEnd()
        #expect(document.isAtEnd)
    }

    /// Not a limit that a slow machine can miss: it prints what a key costs, for `measurements.md`.
    @Test("a key in a long text, and opening one", arguments: [4000, 14_000])
    func speed(lineCount: Int) async throws {
        let words = "The quick brown fox jumps over the lazy dog, again and again and again."
        let text = (0..<lineCount).map { "\($0) \(words)" }.joined(separator: "\n")
        let clock = ContinuousClock()
        var document = NCodeDocument("")
        let opening = clock.measure { document = NCodeDocument(text) }
        let shown = window(with: document)
        defer { shown.close() }
        try await Task.sleep(for: .milliseconds(500))
        document.selection = 100..<100
        let view = document.view.text
        let typing = clock.measure {
            for _ in 0..<50 {
                view.insertText("x", replacementRange: view.selectedRange())
            }
        }
        #expect(document.length == text.utf16.count + 50)
        let size = "\(lineCount) lines, \(text.utf8.count) bytes"
        print("Code document of \(size): opens in \(opening), a key \(typing / 50)")
    }
}
