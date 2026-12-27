import AppKit
import NibtreeCode
import Testing

@testable import NibtreeUI

/// The finder of a pane that is in a window. What it finds is tested in `CodeFindTests`.
@Suite("Find in a view", .serialized)
@MainActor
struct CodeFindViewTests {
    @MainActor
    private final class Notices {
        var all: [String] = []
    }

    private func shown(_ text: String, panes count: Int = 1) -> (panes: [NCodePane], window: NSWindow) {
        let document = NCodeDocument(text)
        document.store.language = .ts
        let window = NSWindow(
            contentRect: CGRect(x: 0, y: 0, width: 500, height: 200 * count), styleMask: [.titled],
            backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        let panes = (0..<count).map { index in
            let pane = NCodePane(of: document)
            pane.view.frame = CGRect(x: 0, y: 200 * index, width: 500, height: 200)
            window.contentView?.addSubview(pane.view)
            return pane
        }
        window.contentView?.layoutSubtreeIfNeeded()
        return (panes, window)
    }

    private func close(_ shown: (panes: [NCodePane], window: NSWindow)) {
        shown.panes.forEach { $0.close() }
        shown.window.close()
    }

    @Test("typing goes to the first match from where the caret was, and the counter follows")
    func typing() {
        let shown = shown("cat dog\ncart cat\ncat")
        defer { close(shown) }
        let (pane, finder) = (shown.panes[0], shown.panes[0].finder)
        pane.selection = 1..<1
        finder.open(replaces: false)
        #expect(finder.isOpen && !finder.isReplaceOpen && finder.counter == "")
        finder.search = "ca"
        #expect(pane.selection == 8..<10 && finder.counter == "2/4")
        finder.search = "cat"
        #expect(pane.selection == 13..<16 && finder.counter == "2/3")
        finder.next()
        finder.next()
        #expect(pane.selection == 0..<3 && finder.counter == "1/3")
        finder.previous()
        #expect(pane.selection == 17..<20)
        finder.search = "bird"
        #expect(finder.counter == "0 results" && finder.problem == "0 results" && pane.selection == 17..<20)
        finder.options.regex = true
        finder.search = "("
        #expect(finder.counter == "Invalid regex" && !finder.isActive)
        finder.search = ""
        #expect(finder.counter == "" && finder.problem == nil)
    }

    @Test("a short selection is looked for, and the last search stays when the bar closes")
    func opening() {
        let shown = shown("one two one\ntwo")
        defer { close(shown) }
        let (pane, finder) = (shown.panes[0], shown.panes[0].finder)
        pane.selection = 4..<7
        finder.open(replaces: true)
        #expect(finder.search == "two" && finder.isReplaceOpen && finder.counter == "1/2")
        finder.close()
        #expect(!finder.isOpen && finder.search == "two")
        pane.selection = 0..<0
        finder.next()
        #expect(pane.selection == 4..<7 && !finder.isOpen)
        pane.selection = 8..<13
        finder.open(replaces: false)
        #expect(finder.search == "two" && !finder.isReplaceOpen)
    }

    @Test("Replace All is one step to undo in both panes, and leaves what was excluded")
    func replacing() {
        let shown = shown("a b a b a", panes: 2)
        defer { close(shown) }
        let (pane, other) = (shown.panes[0], shown.panes[1])
        other.selection = 9..<9
        let finder = pane.finder
        finder.open(replaces: true)
        finder.search = "a"
        finder.replacement = "long"
        #expect(pane.selection == 0..<1)
        finder.exclude()
        #expect(pane.selection == 4..<5 && finder.counter == "1/2")
        finder.replaceAll()
        #expect(pane.document.text == "a b long b long" && finder.counter == "2 replaced")
        #expect(other.selection == 15..<15)
        pane.undo()
        #expect(pane.document.text == "a b a b a")
        pane.redo()
        #expect(pane.document.text == "a b long b long")
        pane.undo()
        finder.replace()
        #expect(pane.document.text == "a b long b a" && pane.selection == 11..<12)
    }

    @Test("a match in a fold opens it, and one out of view goes to the middle")
    func showing() {
        let shown = shown("f() {\n  needle\n}\n" + String(repeating: "x\n", count: 100) + "needle\n" + "y\n")
        defer { close(shown) }
        let (pane, finder) = (shown.panes[0], shown.panes[0].finder)
        pane.marks.hasFoldArrows = true
        pane.fold(line: 0)
        #expect(!pane.code.folds.isEmpty)
        finder.open(replaces: false)
        finder.search = "needle"
        #expect(pane.code.folds.isEmpty && pane.view.clip.minY == 0)
        finder.next()
        let row = pane.code.caretBox(at: pane.head)
        #expect(abs(row.midY - pane.view.clip.midY) < row.height || pane.view.isAtEnd)
        #expect(pane.view.clip.contains(CGPoint(x: row.minX, y: row.midY)))
    }

    @Test("every match gets a caret, but not more than 1000")
    func selecting() {
        let shown = shown(String(repeating: "ab ", count: 1000) + "abc")
        defer { close(shown) }
        let (pane, finder) = (shown.panes[0], shown.panes[0].finder)
        let told = Notices()
        finder.onnotice = { title, detail in told.all.append("\(title). \(detail)") }
        pane.selection = 0..<0
        finder.selectAll()
        #expect(pane.carets.all.count == 1000 && told.all.isEmpty)
        pane.selection = 0..<0
        finder.open(replaces: false)
        finder.search = "ab"
        finder.selectAll()
        #expect(pane.carets.all.count == 1)
        #expect(
            told.all == ["Too many matches to select. Select All Occurrences works up to 1,000 matches."])
    }

    @Test("a search that never ends does not hold the app, and says so")
    func endless() async throws {
        let shown = shown(String(repeating: "a", count: 60) + "!\nb")
        defer { close(shown) }
        let finder = shown.panes[0].finder
        finder.open(replaces: false)
        finder.options.regex = true
        let time = ContinuousClock().measure { finder.search = "(a+)+$" }
        #expect(time < .seconds(1))
        for _ in 0..<1000 where finder.counter != "Too slow" {
            try await Task.sleep(for: .milliseconds(10))
        }
        #expect(finder.counter == "Too slow")
        finder.search = "b"
        #expect(finder.counter == "1/1")
    }

    @Test("Replace, Replace All and Select All say that their search took too long")
    func tooSlow() async throws {
        let text = String(repeating: "a", count: 60) + "!\nb"
        let shown = shown(text)
        defer { close(shown) }
        let finder = shown.panes[0].finder
        finder.open(replaces: true)
        finder.options.regex = true
        finder.search = "(a+)+$"
        let works: [@MainActor () -> Void] = [
            { finder.replace() }, { finder.replaceAll() }, { finder.selectAll() },
        ]
        for work in works {
            // Another count would say it too.
            finder.works[.counting]?.cancel()
            finder.show("")
            work()
            for _ in 0..<1000 where finder.counter != "Too slow" {
                try await Task.sleep(for: .milliseconds(10))
            }
            #expect(finder.counter == "Too slow")
        }
        #expect(shown.panes[0].document.text == text)
    }
}
