import AppKit
import NibtreeTokens
import Testing

@testable import NibtreeUI

@Suite("MergeView")
struct MergeViewTests {
    private let rows = NMergeRows(height: 10, padding: 4)
    private let chunks = [
        NMergeChunk(kind: .modified, left: 0..<1, result: 0..<2, right: 0..<1),
        NMergeChunk(kind: .deleted, left: 3..<5, result: 4..<6, right: 3..<3),
    ]

    private func extents(scroll: CGFloat = 0) -> NMergeExtents {
        NMergeExtents(
            left: NMergeExtent(scroll: scroll, lines: 5), result: NMergeExtent(scroll: scroll, lines: 6),
            right: NMergeExtent(lines: 3))
    }

    @Test("a chunk's tint covers its lines, and a gap has none")
    func tints() {
        let left = NMergeTint.all(chunks, in: .left, count: 5)
        #expect(left.map(\.lines) == [0..<1, 3..<5])
        #expect(left.map(\.kind) == [.modified, .deleted])
        #expect(left.map(\.isClosed) == [true, true])
        #expect(NMergeTint.all(chunks, in: .right, count: 3).map(\.lines) == [0..<1])
    }

    @Test("a chunk past the end of the text is cut, without its last edge")
    func cutTints() {
        let cut = NMergeTint.all(chunks, in: .left, count: 4)
        #expect(cut.map(\.lines) == [0..<1, 3..<4])
        #expect(cut.map(\.isClosed) == [true, false])
        #expect(NMergeTint.all(chunks, in: .left, count: 1).count == 1)
    }

    @Test("a line's top follows the scroll, and stops at the text's end")
    func tops() {
        let extent = NMergeExtent(scroll: 15, lines: 3)
        #expect(rows.top(0, in: extent) == -11)
        #expect(rows.top(2, in: extent) == 9)
        #expect(rows.top(3, in: extent) == 19)
        #expect(rows.top(9, in: extent) == 19)
        #expect(rows.top(-1, in: extent) == -11)
    }

    @Test("ribbons join a chunk's lines, and a gap is a point between two lines")
    func ribbons() {
        let left = rows.ribbons(chunks, from: .left, to: .result, in: extents())
        #expect(left == [
            NConnectorRibbon(index: 0, kind: .modified, aTop: 4, aBottom: 14, bTop: 4, bBottom: 24),
            NConnectorRibbon(index: 1, kind: .deleted, aTop: 34, aBottom: 54, bTop: 44, bBottom: 64),
        ])
        let right = rows.ribbons(chunks, from: .result, to: .right, in: extents(scroll: 20))
        #expect(right[1] == NConnectorRibbon(
            index: 1, kind: .deleted, aTop: 24, aBottom: 44, bTop: 34, bBottom: 34))
        #expect(rows.ribbons([], from: .left, to: .result, in: extents()).isEmpty)
    }
}

/// What the panes draw, and the text views they become.
@Suite("MergeView panes")
@MainActor
struct MergeViewPaneTests {
    private let chunks = [
        NMergeChunk(kind: .conflict, left: 1..<2, result: 1..<2, right: 1..<3),
        NMergeChunk(kind: .added, left: 2..<2, result: 2..<2, right: 4..<5),
    ]

    private func look(_ pane: NMergePane, _ actions: [NMergePaneLook.Action]) -> NMergePaneLook {
        NMergePaneLook(pane: pane, chunks: chunks, actions: actions, lines: 6)
    }

    private func view(
        _ pane: NMergePane, value: String, chunks: [NMergeChunk] = [], actions: [NMergePaneLook.Action] = [],
        scroll: NMergeScroll = NMergeScroll(), onedit: (@MainActor (String) -> Void)? = nil
    ) -> NMergePaneView {
        let props = NMergePaneProps(
            pane: pane, value: value, language: .plain, chunks: chunks, actions: actions, label: "Merge",
            extensions: [], onedit: onedit
        ) { _, _ in }
        let view = NMergePaneView(props: props, palette: .light, partner: scroll)
        view.frame = CGRect(x: 0, y: 0, width: 300, height: 100)
        view.layoutSubtreeIfNeeded()
        return view
    }

    @Test("the buttons' column is there with a handler, and wider when it has two buttons to show")
    func columns() {
        let numbers = GMCodeEditorTokens.gutterMinWidth
        #expect(look(.result, []).gutter == numbers)
        #expect(look(.left, [.apply]).gutter == numbers + 36)
        #expect(look(.left, [.ignore, .apply]).gutter == numbers + 40)
        #expect(NMergePaneLook.buttonsWidth(2, isUsed: false) == 36)
        #expect(NMergePaneLook.buttonsWidth(0, isUsed: true) == 0)
    }

    @Test("each side's buttons are on its chunks' first lines, beside numbers that face the result")
    func buttons() {
        let left = look(.left, [.ignore, .apply])
        #expect(left.isGutterLast)
        // The added chunk is a gap here.
        #expect(left.buttons.map(\.index) == [0, 0])
        #expect(left.buttons.map(\.row) == [1, 1])
        #expect(left.buttons.map { left.box($0).minX } == [2, 20])
        #expect(left.buttons.map { left.title($0) } == ["Ignore left change", "Apply left change"])
        let right = look(.right, [.apply, .ignore])
        #expect(!right.isGutterLast)
        #expect(right.buttons.map(\.row) == [1, 1, 4, 4])
        #expect(right.box(right.buttons[0]).minX == right.numbersWidth + 2)
        let box = right.box(right.buttons[2])
        #expect(abs(box.midY - (right.top(4) + right.line.height / 2)) < 0.02)
    }

    @Test("only the rows in sight are drawn")
    func rows() {
        let look = look(.result, [])
        #expect(look.rows(from: 0, to: 10) == 0..<1)
        #expect(look.rows(from: -50, to: 500) == 0..<6)
        #expect(look.rows(from: 400, to: 500).isEmpty)
    }

    @Test("a pane says when its text does not fit, with its gutter")
    func overflow() {
        let page = NCodePage.shared("one\ntwo\nthree\nfour\nfive\nsix", language: .plain)
        let sheet = NMergePaneSheet(look: look(.left, [.ignore, .apply]), page: page)
        let size = sheet.contentSize
        #expect(!sheet.overflows(size))
        #expect(sheet.overflows(CGSize(width: size.width - 1, height: size.height)))
        #expect(sheet.overflows(CGSize(width: size.width, height: size.height - 1)))
    }

    @Test("the result can be edited and is heard, the sides are read only")
    func editing() {
        var heard: [String] = []
        let result = view(.result, value: "one\ntwo") { heard.append($0) }
        result.text.setSelectedRange(NSRange(location: 0, length: 0))
        result.text.insertTab(nil)
        #expect(heard == ["  one\ntwo"])
        let left = view(.left, value: "one\ntwo")
        #expect(!left.text.isEditable)
        #expect(!left.text.marksActiveLine)
        left.text.insertTab(nil)
        #expect(left.text.string == "one\ntwo")
    }

    @Test("a scrolled pane takes the others along, a shorter one to its end")
    func scrolling() {
        let scroll = NMergeScroll()
        let long = (1...100).map { "line \($0)" }.joined(separator: "\n")
        let left = view(.left, value: "one\ntwo", scroll: scroll)
        let result = view(.result, value: long, scroll: scroll)
        let right = view(.right, value: long, scroll: scroll)
        for pane in [left, result, right] {
            scroll.join(pane)
        }
        result.follow(400)
        #expect(abs(result.offset - 400) < 1)
        #expect(abs(right.offset - 400) < 1)
        #expect(left.offset == 0)
        #expect(result.extent.lines == 100)
    }
}
