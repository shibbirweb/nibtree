import AppKit
import SwiftUI
import Testing

@testable import NibtreeUI

/// A text that outlives its editor.
@Suite("Code document", .serialized)
@MainActor
struct CodeDocumentTests {
    /// A window with an editor for each pane, laid out side by side.
    private func window(
        with panes: [NCodePane], language: NCodeLanguage = .plain, height: CGFloat = 200
    ) -> NSWindow {
        let editors = HStack(spacing: 0) {
            ForEach(panes.indices, id: \.self) { index in
                NCodeEditor(pane: panes[index], language: language, label: "Text")
            }
        }
        let host = NSHostingView(rootView: editors)
        host.sizingOptions = []
        host.frame = CGRect(x: 0, y: 0, width: 400 * CGFloat(panes.count), height: height)
        let window = NSWindow(contentRect: host.frame, styleMask: .borderless, backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentView = host
        host.layoutSubtreeIfNeeded()
        for pane in panes {
            pane.view.layoutSubtreeIfNeeded()
        }
        return window
    }

    private func type(_ words: String, in pane: NCodePane) {
        pane.view.text.insertText(words, replacementRange: pane.view.text.selectedRange())
    }

    @Test("several edits are one step to undo, and only say that the text is another one")
    func edits() {
        let document = NCodeDocument("one  \r\ntwo\t\nthree")
        let pane = NCodePane(of: document)
        #expect(document.text == "one  \ntwo\t\nthree")
        var heard = 0
        document.onedit = { heard += 1 }
        pane.selection = 7..<7
        document.make([NCodeDocument.Edit(3..<5, ""), NCodeDocument.Edit(9..<10, "")])
        #expect(document.text == "one\ntwo\nthree")
        #expect(pane.selection == 5..<5)
        #expect(heard == 1)
        #expect(document.isSame(as: "one\ntwo\nthree") && !document.isSame(as: "one\ntwo\nThree"))
        pane.undo()
        #expect(document.text == "one  \ntwo\t\nthree")
        #expect(pane.selection == 7..<7)
        #expect(heard == 2)
        pane.redo()
        #expect(document.text == "one\ntwo\nthree")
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
        let pane = NCodePane(of: document)
        pane.selection = 4..<99
        #expect(pane.selection == 4..<10)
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

    private let long = (0..<4000).map { "line \($0)" }.joined(separator: "\n")

    @Test("the view, the caret and undo are there again in the next editor")
    func outlives() async throws {
        let document = NCodeDocument(long)
        let pane = NCodePane(of: document)
        pane.show(top: 1500.5)
        #expect(pane.topLine == 1500.5)
        let first = window(with: [pane])
        try await Task.sleep(for: .milliseconds(100))
        let top = try #require(pane.topLine)
        #expect(abs(top - 1500.5) < 0.1)
        #expect(!pane.isAtEnd)
        let height = NCodeEditorLook.line.height
        let scrolled = pane.view.text.visibleRect.minY
        #expect(abs(scrolled - (NCodeEditorLook.paddingY + 1500.5 * height)) < 1)
        let caret = document.place(line: 1503, column: 4)
        pane.selection = caret..<caret
        type("!", in: pane)
        first.contentView = NSView()
        first.close()
        #expect(pane.view.window == nil)
        #expect(abs((pane.topLine ?? 0) - 1500.5) < 0.1)

        let second = window(with: [pane])
        defer { second.close() }
        try await Task.sleep(for: .milliseconds(100))
        #expect(pane.view.window === second)
        #expect(abs((pane.topLine ?? 0) - 1500.5) < 0.1)
        #expect(pane.head == caret + 1)
        pane.undo()
        #expect(document.isSame(as: long))
        #expect(pane.head == caret)
        pane.showEnd()
        #expect(pane.isAtEnd)
    }

    @Test("a jump puts its line in the middle, at the start of the text as near as it goes")
    func jumps() async throws {
        let pane = NCodePane(of: NCodeDocument(long))
        #expect(!pane.isOnScreen)
        let shown = window(with: [pane])
        defer { shown.close() }
        try await Task.sleep(for: .milliseconds(100))
        #expect(pane.isOnScreen)
        pane.show(middle: 2000)
        let line = pane.view.text.lineBox(2000)
        #expect(abs(line.midY - pane.view.text.visibleRect.midY) < 1)
        pane.show(middle: 1)
        #expect(pane.topLine == 0)
        // The next one asks for the top again.
        pane.show(top: 1000)
        #expect(abs((pane.topLine ?? 0) - 1000) < 0.1)
    }

    @Test("the places are right again after the colors came, which change every line")
    func colored() async throws {
        let code = (0..<3000).map { "const value\($0) = \"text\"; // note" }.joined(separator: "\n")
        let pane = NCodePane(of: NCodeDocument(code))
        pane.show(top: 2000)
        let shown = window(with: [pane], language: .ts)
        defer { shown.close() }
        try await Task.sleep(for: .seconds(1))
        let height = NCodeEditorLook.line.height
        #expect(abs(pane.view.text.visibleRect.minY - (NCodeEditorLook.paddingY + 2000 * height)) < 1)
        #expect(abs((pane.topLine ?? 0) - 2000) < 0.1)
    }

    @Test("two panes show one text: what one types and undoes leaves the caret and the view of the other on their text")
    func twoPanes() async throws {
        let document = NCodeDocument(long)
        let (one, other) = (NCodePane(of: document), NCodePane(of: document))
        let shown = window(with: [one, other])
        defer { shown.close() }
        one.selection = 0..<0
        let place = document.place(line: 2005, column: 2)
        other.selection = place..<(place + 3)
        other.show(top: 2000.5)
        try await Task.sleep(for: .milliseconds(100))
        type("a\nb\n", in: one)
        #expect(document.text.hasPrefix("a\nb\nline 0"))
        #expect(one.selection == 4..<4)
        #expect(other.selection == (place + 4)..<(place + 7))
        #expect(abs((other.topLine ?? 0) - 2002.5) < 0.1)
        // Its own edit, above which the first one's stays.
        other.selection = (place + 4)..<(place + 4)
        type("x", in: other)
        #expect(one.selection == 4..<4)
        #expect((one.topLine ?? 9) < 0.1)
        // One history: the last edit goes first, whoever asks.
        other.undo()
        #expect(one.selection == 4..<4 && (one.topLine ?? 9) < 0.1)
        #expect(other.selection == (place + 4)..<(place + 4))
        one.undo()
        #expect(document.isSame(as: long))
        #expect(one.selection == 0..<0)
        #expect(other.selection == place..<place)
        #expect(abs((other.topLine ?? 0) - 2000.5) < 0.1)
        one.redo()
        #expect(document.lineCount == 4002)
    }

    @Test("another pane of a text changes nothing in it: comments stay italic, headings bold")
    func looksStay() {
        for (language, code) in [(NCodeLanguage.ts, "const a = 1; // note"), (.md, "# Title\n\n*word* **bold**")] {
            let document = NCodeDocument(code)
            let one = NCodePane(of: document)
            let shown = window(with: [one], language: language)
            defer { shown.close() }
            let storage = document.store.storage
            let before = NSAttributedString(attributedString: storage)
            let plain = NCodePage.font(.plain)
            var fonts: Set<NSFont> = []
            before.enumerateAttribute(.font, in: NSRange(location: 0, length: before.length)) { font, _, _ in
                fonts.insert(font as? NSFont ?? plain)
            }
            #expect(fonts.count > 1)
            let other = NCodePane(of: document)
            #expect(storage.isEqual(to: before))
            #expect(other.view.text.textStorage === storage)
        }
    }

    @Test("a pane that closed is gone from memory, while the other one goes on")
    func closes() async throws {
        let document = NCodeDocument(long)
        let staying = NCodePane(of: document)
        weak var view: NCodeEditorView?
        weak var text: NCodeEditorText?
        do {
            let closing = NCodePane(of: document)
            view = closing.view
            text = closing.view.text
            let shown = window(with: [staying, closing])
            try await Task.sleep(for: .milliseconds(100))
            type("typed ", in: closing)
            closing.close()
            #expect(closing.view.superview == nil)
            shown.contentView = NSView()
            shown.close()
        }
        for _ in 0..<100 where view != nil || text != nil {
            try await Task.sleep(for: .milliseconds(20))
        }
        #expect(view == nil)
        #expect(text == nil)
        #expect(document.store.storage.layoutManagers.count == 1)
        staying.undo()
        #expect(document.isSame(as: long))
    }

    @Test("a pane says when it gets the keyboard, without a click")
    func keyboard() async throws {
        let document = NCodeDocument("one\n")
        let (one, other) = (NCodePane(of: document), NCodePane(of: document))
        var heard: [String] = []
        one.onfocus = { heard.append("one") }
        other.onfocus = { heard.append("other") }
        one.onblur = { heard.append("left one") }
        let shown = window(with: [one, other])
        defer { shown.close() }
        one.takeKeyboard()
        try await Task.sleep(for: .milliseconds(100))
        #expect(one.hasKeyboard && !other.hasKeyboard)
        other.takeKeyboard()
        try await Task.sleep(for: .milliseconds(100))
        #expect(other.hasKeyboard)
        #expect(heard == ["one", "left one", "other"])
    }

    /// Not a limit that a slow machine can miss: it prints what a key costs, for `measurements.md`.
    @Test("a key in a long text, in one editor and in two", arguments: [4000, 14_000], [1, 2])
    func speed(lineCount: Int, paneCount: Int) async throws {
        let words = "The quick brown fox jumps over the lazy dog, again and again and again."
        let text = (0..<lineCount).map { "\($0) \(words)" }.joined(separator: "\n")
        let clock = ContinuousClock()
        let start = clock.now
        let document = NCodeDocument(text)
        let panes = (0..<paneCount).map { _ in NCodePane(of: document) }
        let shown = window(with: panes)
        let opening = clock.now - start
        defer { shown.close() }
        try await Task.sleep(for: .milliseconds(500))
        panes[0].selection = 100..<100
        let typing = clock.measure {
            for _ in 0..<50 {
                type("x", in: panes[0])
            }
        }
        #expect(document.length == text.utf16.count + 50)
        let size = "\(lineCount) lines, \(text.utf8.count) bytes, \(paneCount) panes"
        print("Code document of \(size): opens in \(opening), a key \(typing / 50)")
    }
}
