import AppKit
import NibtreeCode
import Testing

@testable import NibtreeUI

/// The completion list over a macOS text view: when it opens and closes, its keys, and that no text is lost.
@Suite("Code completion in a view", .serialized, .timeLimit(.minutes(2)))
@MainActor
struct CodeOffersViewTests {
    private let nowhere = NSRange(location: NSNotFound, length: 0)

    /// Two panes of one text in a window that is on no screen; the left one has the keyboard.
    private func open(
        _ words: String, _ language: NCodeLanguage = .ts, aids: NCodeAids = NCodeAids(completes: true)
    ) -> (left: NCodePane, right: NCodePane, window: NSWindow) {
        let document = NCodeDocument(words)
        document.store.language = language
        let panes = (left: NCodePane(of: document), right: NCodePane(of: document))
        let window = NSWindow(
            contentRect: CGRect(x: 0, y: 0, width: 800, height: 300), styleMask: [.titled], backing: .buffered,
            defer: true)
        window.isReleasedWhenClosed = false
        for (index, pane) in [panes.left, panes.right].enumerated() {
            pane.aids = aids
            pane.view.frame = CGRect(x: index * 400, y: 0, width: 400, height: 300)
            window.contentView?.addSubview(pane.view)
            pane.view.layoutSubtreeIfNeeded()
        }
        window.makeFirstResponder(panes.left.code)
        return (panes.left, panes.right, window)
    }

    private func type(_ words: String, in pane: NCodePane) {
        for letter in words {
            pane.code.insertText(String(letter), replacementRange: nowhere)
        }
    }

    /// Waits until the search is over, however busy the machine is, and until the list's keys work.
    private func list(of pane: NCodePane, line: SourceLocation = #_sourceLocation) async throws -> [String] {
        let (text, offers) = (pane.code, pane.code.offers)
        #expect(offers.isSearching || offers.isOpen, "nothing was looked for", sourceLocation: line)
        while offers.isSearching {
            try await Task.sleep(for: .milliseconds(20))
        }
        if !offers.isOpen {
            let hasKeyboard = text.window?.firstResponder === text
            Issue.record(
                "no list: keyboard \(hasKeyboard), seen \(text.visibleRect), caret \(text.caretBox(at: text.head))",
                sourceLocation: line)
        }
        try await Task.sleep(for: .milliseconds(80))
        return pane.code.offers.rows.map(\.offer.label)
    }

    private func press(_ code: UInt16, _ flags: NSEvent.ModifierFlags = [], in pane: NCodePane) throws -> Bool {
        let event = try #require(
            NSEvent.keyEvent(
                with: .keyDown, location: .zero, modifierFlags: flags, timestamp: 0, windowNumber: 0, context: nil,
                characters: " ", charactersIgnoringModifiers: " ", isARepeat: false, keyCode: code))
        return pane.code.offers.take(event)
    }

    @Test("a word goes in at every caret in both panes, as one step to undo")
    func accepting() async throws {
        let (left, right, window) = open("total\n\n")
        defer {
            [left, right].forEach { $0.close() }
            window.close()
        }
        right.selection = 3..<3
        left.code.select(NCodeCarets([NCodeCaret(6), NCodeCaret(7)]))
        type("to", in: left)
        // The other caret's word is one too.
        #expect(try await list(of: left) == ["to", "total"])
        #expect(!right.code.offers.isOpen)
        #expect(try press(125, in: left))
        #expect(try press(36, in: left))
        #expect(left.document.text == "total\ntotal\ntotal")
        #expect(left.code.carets.all.map(\.head) == [11, 17] && right.selection == 3..<3)
        #expect(!left.code.offers.isOpen && window.firstResponder === left.code)
        left.undo()
        #expect(left.document.text == "total\nto\nto")
        left.redo()
        #expect(left.document.text == "total\ntotal\ntotal")
    }

    @Test("Escape closes only the list, then its keys are the editor's again")
    func escape() async throws {
        let (left, right, window) = open("total\n\n")
        defer {
            [left, right].forEach { $0.close() }
            window.close()
        }
        left.code.select(NCodeCarets([NCodeCaret(6), NCodeCaret(7)]))
        type("t", in: left)
        _ = try await list(of: left)
        #expect(try press(53, in: left))
        #expect(!left.code.offers.isOpen && left.code.carets.all.count == 2)
        #expect(try !press(53, in: left))
        #expect(try !press(125, in: left))
        #expect(try !press(36, in: left))
    }

    @Test("the arrows go round, a page stops at the ends")
    func arrows() async throws {
        let (left, right, window) = open((0..<30).map { "word\($0)" }.joined(separator: "\n") + "\n", .rust)
        defer {
            [left, right].forEach { $0.close() }
            window.close()
        }
        left.selection = left.document.length..<left.document.length
        type("w", in: left)
        // The text is longer than its view, and goes with the caret.
        #expect(left.code.visibleRect.maxY >= left.code.caretBox(at: left.code.head).maxY)
        let words = try await list(of: left)
        try #require(words.count == 30)
        let offers = left.code.offers
        #expect(try press(126, in: left) && offers.selected == 29)
        #expect(try press(125, in: left) && offers.selected == 0)
        #expect(try press(121, in: left) && offers.selected > 5)
        #expect(try press(116, in: left) && offers.selected == 0)
        // Another letter keeps the row that somebody went to, when it is still there.
        #expect(try press(125, in: left))
        let label = offers.rows[offers.selected].offer.label
        type("o", in: left)
        try #require(offers.isOpen)
        #expect(offers.rows[offers.selected].offer.label == label)
    }

    @Test("it opens at the end of a long text whose lines wrap, also after a Return that scrolls")
    func wrapped() async throws {
        let line = String(repeating: "words ", count: 40) + "\n"
        let (left, right, window) = open(String(repeating: line, count: 30), .rust)
        defer {
            [left, right].forEach { $0.close() }
            window.close()
        }
        left.code.wraps = true
        left.view.needsLayout = true
        left.view.layoutSubtreeIfNeeded()
        left.selection = left.document.length..<left.document.length
        type("w", in: left)
        #expect(try await list(of: left) == ["words"])
        left.code.offers.close()
        left.code.insertNewline(nil)
        type("w", in: left)
        #expect(try await list(of: left).contains("words"))
    }

    @Test("a caret that moves, the other pane, an input method and the loss of the keyboard close it")
    func closing() async throws {
        let (left, right, window) = open("total\n")
        defer {
            [left, right].forEach { $0.close() }
            window.close()
        }
        let works: [(NCodePane) -> Void] = [
            { $0.selection = 0..<0 },
            { _ in right.code.insertText("x", replacementRange: NSRange(location: NSNotFound, length: 0)) },
            {
                $0.code.setMarkedText(
                    "k", selectedRange: NSRange(location: 1, length: 0),
                    replacementRange: NSRange(location: NSNotFound, length: 0))
            },
            { _ in window.makeFirstResponder(right.code) },
        ]
        for work in works {
            left.code.unmarkText()
            window.makeFirstResponder(left.code)
            left.document.make([NCodeDocument.Edit(0..<left.document.length, "total\n")])
            left.selection = 6..<6
            type("t", in: left)
            #expect(try await list(of: left).contains("total"))
            work(left)
            #expect(!left.code.offers.isOpen)
        }
    }

    @Test("without the setting, or in a text that cannot be typed in, there is none")
    func off() async throws {
        let (left, right, window) = open("total\n", aids: NCodeAids())
        defer {
            [left, right].forEach { $0.close() }
            window.close()
        }
        left.selection = 6..<6
        type("t", in: left)
        #expect(try !press(49, .control, in: left))
        left.aids = NCodeAids(completes: true, completesOnTyping: false)
        type("o", in: left)
        #expect(!left.code.offers.isOpen && !left.code.offers.isSearching)
        #expect(try press(49, .control, in: left))
        #expect(try await list(of: left).contains("total"))
        left.code.offers.close()
        left.code.isEditable = false
        #expect(try !press(49, .control, in: left))
    }
}
