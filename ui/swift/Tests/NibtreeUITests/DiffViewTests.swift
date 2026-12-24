import AppKit
import NibtreeTokens
import Testing

@testable import NibtreeUI

@Suite("DiffView")
struct DiffViewTests {
    private func rows(_ old: String, _ new: String) -> (a: [NDiffRow], b: [NDiffRow]) {
        let (a, b) = (NDiffText(old), NDiffText(new))
        return NDiffRows.sides(a, b, NDiffChunk.all(from: a, to: b))
    }

    private func inline(_ old: String, _ new: String) -> [NDiffRow] {
        let (a, b) = (NDiffText(old), NDiffText(new))
        return NDiffRows.inline(a, b, NDiffChunk.all(from: a, to: b)).rows
    }

    @Test("a text's lines, a newline in the line it ends")
    func lines() {
        let text = NDiffText("one\r\ntwo\n")
        #expect(text.starts == [0, 4, 8])
        #expect(text.range(1) == 4..<7)
        #expect(text.range(2) == 8..<8)
        #expect([0, 3, 4, 7, 8].map { text.line(at: $0) } == [0, 0, 1, 1, 2])
        #expect(text.start(3) == 9)
        #expect(NDiffText("").starts == [0])
    }

    @Test("a tab counts as the spaces it is drawn as")
    func tabs() {
        #expect(NDiffText("ab").columns(0) == nil)
        #expect(NDiffText("a\tb").columns(0) == [0, 1, 4, 5])
        #expect(NDiffText("x\n\t\u{1F600}").columns(1) == [0, 4, 5, 6])
    }

    @Test("a changed line is a chunk with its newline, and says which words changed")
    func changedLine() {
        let (a, b) = (NDiffText("one\ntwo\nthree"), NDiffText("one\n2\nthree"))
        let chunks = NDiffChunk.all(from: a, to: b)
        #expect(chunks == [
            NDiffChunk(changes: [NDiffChange(0, 3, 0, 1)], fromA: 4, toA: 8, fromB: 4, toB: 6),
        ])
        #expect(chunks.first?.kind == .modified)
        let sides = rows("one\ntwo\nthree", "one\n2\nthree")
        #expect(sides.a.map(\.kind) == [.same, .changed, .same])
        #expect(sides.a[1].words == [0..<3])
        #expect(sides.b[1].words == [0..<1])
        #expect(sides.b.map(\.number) == [1, 2, 3])
    }

    @Test("lines on one side only get fillers on the other, which marks where they go")
    func inserted() {
        let sides = rows("a\nb\n", "a\nx\nb\n")
        #expect(sides.a.map(\.kind) == [.same, .filler, .same, .same])
        #expect(sides.b.map(\.kind) == [.same, .changed, .same, .same])
        #expect(sides.a[2].gap == .added)
        #expect(sides.a.map(\.number) == [1, nil, 2, 3])
        #expect(sides.b[1].chunk == .added)
        let turned = rows("a\nx\nb\n", "a\nb\n")
        #expect(turned.b[2].gap == .deleted)
        #expect(turned.a[1].chunk == .deleted)
    }

    @Test("at the end, the filler goes under the last empty line, as in CodeMirror")
    func atTheEnd() {
        let sides = rows("x\n", "x\ny\n")
        #expect(sides.a.map(\.kind) == [.same, .same, .filler])
        #expect(sides.a[1].gap == .added)
        #expect(sides.b.map(\.kind) == [.same, .changed, .same])
    }

    @Test("both sides always have as many rows, and every line has one")
    func balanced() {
        let texts = ["", "a", "a\n", "a\nb\nc", "b\n\nc\nd\n", "x\ny\nz\na\nb", "\n\n\n"]
        for old in texts {
            for new in texts {
                let sides = rows(old, new)
                #expect(sides.a.count == sides.b.count)
                #expect(sides.a.compactMap(\.number) == Array(1...NDiffText(old).starts.count))
                #expect(sides.b.compactMap(\.number) == Array(1...NDiffText(new).starts.count))
                #expect(inline(old, new).compactMap(\.number) == Array(1...NDiffText(new).starts.count))
            }
        }
    }

    @Test("inline, the old lines are above the new ones and have no number")
    func oneColumn() {
        let changed = inline("one\ntwo\nthree", "one\n2\nthree")
        #expect(changed.map(\.kind) == [.same, .removed, .changed, .same])
        #expect(changed.map(\.number) == [1, nil, 2, 3])
        #expect(changed[1].text == 1)
        #expect(changed[1].words == [0..<3])
        #expect(inline("a\nx\nb\n", "a\nb\n").map(\.kind) == [.same, .removed, .same, .same])
    }
}

/// The panes a diff draws, and the text view one becomes.
@Suite("DiffView panes")
@MainActor
struct DiffViewPaneTests {
    private func look(
        _ old: String, _ new: String, _ layout: NDiffViewLayout, _ side: NDiffPaneLook.Side = .modified
    ) -> NDiffPaneLook {
        let panes = NDiffPanes.shared(old, new, layout: layout, language: .plain)
        let pane = side == .original ? panes.original ?? panes.modified : panes.modified
        return NDiffPaneLook(pane: pane, layout: layout, side: side)
    }

    @Test("the numbers' column has room for the signs or the bar")
    func gutters() {
        let least = GMCodeEditorTokens.gutterMinWidth
        #expect(look("a", "b", .split).gutter == least)
        #expect(look("a", "b", .aligned).gutter == least + GMDiffFrameTokens.signWidth)
        #expect(look("a", "b", .inline).gutter == least + 3)
        #expect(look("a", "b", .split, .original).isGutterLast)
        #expect(!look("a", "b", .split).isGutterLast)
        #expect(!look("a", "b", .aligned, .original).isGutterLast)
    }

    @Test("both sides are as tall, and say when they do not fit")
    func sizes() {
        let (old, new) = (look("a", "a\nb\nc", .split, .original), look("a", "a\nb\nc", .split))
        #expect(old.contentSize.height == new.contentSize.height)
        #expect(abs(new.contentSize.height - (3 * new.line.height + 8)) < 0.02)
        #expect(!new.overflows(CGSize(width: 200, height: 100)))
        #expect(new.overflows(CGSize(width: 200, height: 40)))
        #expect(new.overflows(CGSize(width: 50, height: 100)))
        #expect(new.rows(from: 0, to: 10) == 0..<1)
        #expect(new.rows(from: -50, to: 500) == 0..<3)
        #expect(new.rows(from: 400, to: 500).isEmpty)
    }

    @Test("the colors go by kind side by side, by side when aligned")
    func colors() {
        let added = look("a\nb\n", "a\nx\nb\n", .split)
        #expect(added.numberColor(added.pane.rows[1]) == .diffAdded)
        #expect(added.lineColor == .diffModified)
        let gap = look("a\nb\n", "a\nx\nb\n", .split, .original)
        #expect(gap.gapColor(gap.pane.rows[2]) == .diffAddedEdge)
        let aligned = look("a\nb\n", "a\nx\nb\n", .aligned, .original)
        #expect(aligned.gapColor(aligned.pane.rows[2]) == nil)
        #expect(aligned.lineColor == .diffRemoved)
        #expect(aligned.pane.fillers == [1..<2])
        let inline = look("a\nx\nb\n", "a\nb\n", .inline)
        #expect(inline.barColor(inline.pane.rows[1]) == .danger)
        #expect(inline.barColor(inline.pane.rows[0]) == nil)
    }

    @Test("the live text has every line with its tabs, and no line for a filler")
    func liveText() {
        let split = NDiffPaneText(look: look("a\nb\n", "a\n\tx y\nb\n", .split), palette: .light)
        #expect(split.string == "a\n\tx y\nb\n")
        #expect(!split.isEditable)
        let old = NDiffPaneText(look: look("a\nb\n", "a\n\tx y\nb\n", .split, .original), palette: .light)
        #expect(old.string == "a\nb\n")
        let inline = NDiffPaneText(look: look("one\ntwo", "one\n2", .inline), palette: .dark)
        #expect(inline.string == "one\ntwo\n2")
    }

    @Test("a live line is where the resting one is, under its filler")
    func liveRows() throws {
        let look = look("a\nb\n", "a\nx\nb\n", .split, .original)
        let text = NDiffPaneText(look: look, palette: .light)
        let manager = try #require(text.layoutManager)
        let glyph = manager.glyphIndexForCharacter(at: 2)
        let row = manager.lineFragmentRect(forGlyphAt: glyph, effectiveRange: nil)
        #expect(abs(row.maxY + NDiffPaneLook.paddingY - look.top(3)) < 0.02)
        #expect(abs(row.height - 2 * look.line.height) < 0.02)
    }
}
