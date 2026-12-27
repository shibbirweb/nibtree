import AppKit
import NibtreeCode
import Testing

@testable import NibtreeUI

/// Folding and what stands beside the text, in panes that are in a window.
@Suite("Folds and overlays in a view", .serialized)
@MainActor
struct CodeFoldsViewTests {
    private static let code = """
        class A {
          one() {
            if (a) {
              b
            } else {
              c
            }
          }
        }
        // the end
        """

    private func shown(_ text: String, panes count: Int = 1) -> (panes: [NCodePane], window: NSWindow) {
        let document = NCodeDocument(text)
        let window = NSWindow(
            contentRect: CGRect(x: 0, y: 0, width: 500, height: 200 * count), styleMask: [.titled],
            backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        let panes = (0..<count).map { index in
            let pane = NCodePane(of: document)
            pane.document.store.language = .ts
            pane.view.frame = CGRect(x: 0, y: 200 * index, width: 500, height: 200)
            pane.marks.hasFoldArrows = true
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

    /// The rows whose text macOS lays out at another height than the numbers have them.
    private func strayRows(_ code: NCodeEditorText) -> [Int] {
        code.layOut(through: code.lineCount - 1)
        return (0..<code.codeRows.count).filter { row in
            let units = code.units(ofRow: row)
            let top = code.lineBox(code.codeRows.lines(ofRow: row).lowerBound).minY
            return code.folds.shown(in: units).contains { part in
                guard !part.isEmpty, let layoutManager = code.layoutManager else {
                    return false
                }
                let glyph = layoutManager.glyphIndexForCharacter(at: part.upperBound - 1)
                let box = layoutManager.lineFragmentRect(forGlyphAt: glyph, effectiveRange: nil)
                return abs(box.minY + code.textContainerOrigin.y - top) > 0.1
                    || layoutManager.propertyForGlyph(at: glyph) == .null
            }
        }
    }

    @Test("a fold takes its lines out of the rows, also two in one row, and opens again")
    func rows() {
        let shown = shown(Self.code)
        defer { close(shown) }
        let code = shown.panes[0].code
        #expect(code.codeRows.count == 10)
        shown.panes[0].fold(line: 2)
        #expect(code.codeRows.lines(ofRow: 2) == 2...4)
        #expect(strayRows(code) == [])
        code.selectRow(2)
        shown.panes[0].run(.collapse)
        #expect(code.codeRows.lines(ofRow: 2) == 2...6)
        #expect(strayRows(code) == [])
        #expect(code.caretBox(at: code.starts[6] + 5).minX > code.caretBox(at: code.starts[2] + 12).minX)
        shown.panes[0].run(.expandAll)
        #expect(code.codeRows.count == 10)
        #expect(strayRows(code) == [])
    }

    @Test("a fold survives an edit above it and behind it, and one in it opens it")
    func edits() {
        let shown = shown(Self.code)
        defer { close(shown) }
        let (pane, code) = (shown.panes[0], shown.panes[0].code)
        pane.fold(line: 1)
        let count = code.codeRows.count
        pane.selection = 0..<0
        code.insertText("x\n", replacementRange: NSRange(location: NSNotFound, length: 0))
        #expect(code.codeRows.count == count + 1)
        let end = code.starts[8] + 3
        pane.selection = end..<end
        code.insertText("yz", replacementRange: NSRange(location: NSNotFound, length: 0))
        #expect(code.codeRows.count == count + 1)
        #expect(strayRows(code) == [])
        pane.undo()
        pane.undo()
        #expect(pane.document.text == Self.code && code.codeRows.count == count)
        pane.selection = code.folds.hidden[0].upperBound..<code.folds.hidden[0].upperBound
        code.deleteBackward(nil)
        #expect(code.folds.isEmpty)
    }

    @Test("what goes to a place in a fold opens it, and arrows go over it")
    func carets() {
        let shown = shown(Self.code)
        defer { close(shown) }
        let (pane, code) = (shown.panes[0], shown.panes[0].code)
        pane.fold(line: 1)
        let fold = code.folds.hidden[0]
        pane.selection = fold.lowerBound..<fold.lowerBound
        code.doCommand(by: #selector(NSResponder.moveRight(_:)))
        #expect(pane.selection == fold.upperBound..<fold.upperBound)
        code.doCommand(by: #selector(NSResponder.moveLeft(_:)))
        #expect(pane.selection == fold.lowerBound..<fold.lowerBound)
        #expect(!code.folds.isEmpty)
        pane.selection = fold.lowerBound + 5..<fold.lowerBound + 5
        #expect(code.folds.isEmpty)
    }

    @Test("each pane folds on its own, and an edit in one keeps the folds of the other")
    func panes() {
        let shown = shown(Self.code, panes: 2)
        defer { close(shown) }
        let (one, other) = (shown.panes[0], shown.panes[1])
        one.fold(line: 1)
        #expect(other.code.folds.isEmpty)
        let place = one.code.folds.hidden[0].lowerBound + 6
        other.selection = place..<place
        other.code.insertText("q\nr", replacementRange: NSRange(location: NSNotFound, length: 0))
        #expect(one.code.folds.hidden.count == 1)
        #expect(strayRows(one.code) == [] && strayRows(other.code) == [])
        #expect(one.code.codeRows.count + 7 == other.code.codeRows.count)
    }

    @Test("the caret at the very end of wrapped lines keeps the view there, below the pinned lines")
    func end() {
        let shown = shown("a {\n" + String(repeating: "  some words\n", count: 100))
        defer { close(shown) }
        let (pane, code) = (shown.panes[0], shown.panes[0].code)
        pane.marks.hasStickyScroll = true
        code.wraps = true
        shown.window.contentView?.layoutSubtreeIfNeeded()
        pane.showEnd()
        #expect(pane.view.pinned?.lines == [0])
        let top = pane.view.clip.minY
        #expect(top > 0)
        var rows: [CGRect] = []
        let reveal = code.onreveal
        code.onreveal = { row in
            rows.append(row)
            reveal?(row)
        }
        code.select(NCodeCarets(NCodeCaret(code.storage.length)))
        code.showCaret()
        // The row of a letter behind the last one would be an empty box at the top of the text.
        #expect(rows.count == 1)
        #expect(rows.allSatisfy { abs($0.minY - code.lineBox(code.lineCount - 1).minY) < 1 })
        #expect(pane.view.clip.minY >= top)
    }

    @Test("the arrows are buttons that say what they do")
    func voice() {
        let shown = shown(Self.code)
        defer { close(shown) }
        let numbers = shown.panes[0].view.subviews.compactMap { $0 as? NCodeEditorNumbers }.first
        let words = {
            numbers?.accessibilityChildren()?.compactMap { ($0 as? NSAccessibilityElement)?.accessibilityLabel() }
        }
        #expect(words() == ["Fold line 1", "Fold line 2", "Fold line 3", "Fold line 5"])
        shown.panes[0].fold(line: 1)
        #expect(words() == ["Fold line 1", "Unfold line 2"])
    }

    @Test("what is off does not exist, and what is on has its place")
    func sides() {
        let lines = String(repeating: "  x\n", count: 100)
        let shown = shown("a {\n" + lines + "}\n")
        defer { close(shown) }
        let (pane, view) = (shown.panes[0], shown.panes[0].view)
        #expect(view.pinned == nil && view.map == nil && view.strip == nil)
        (pane.marks.hasStickyScroll, pane.marks.hasMinimap, pane.marks.hasMarkStrip) = (true, true, true)
        shown.window.contentView?.layoutSubtreeIfNeeded()
        #expect(view.map?.frame.maxX == view.strip?.frame.minX)
        pane.show(top: 50)
        #expect(view.pinned?.lines == [0])
        pane.show(top: 0)
        #expect(view.pinned?.isHidden == true)
        pane.lineMarks = [NCodeLineMark(3..<5, .added)]
        pane.document.make([NCodeDocument.Edit(0..<0, "\n\n")])
        #expect(pane.lineMarks == [NCodeLineMark(5..<7, .added)])
        pane.marks = NCodeMarks()
        shown.window.contentView?.layoutSubtreeIfNeeded()
        #expect(view.pinned == nil && view.map == nil && view.strip == nil)
    }
}

extension NCodeEditorText {
    /// The caret at the start of a row.
    fileprivate func selectRow(_ row: Int) {
        let place = starts[codeRows.lines(ofRow: row).lowerBound]
        select(place..<place)
    }
}
