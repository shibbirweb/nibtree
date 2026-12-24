import AppKit
import NibtreeTokens
import SwiftUI
import Testing

@testable import NibtreeUI

/// NReorderList's moves, drag scrolling, sizes and where its rows are.
@Suite("ReorderList")
@MainActor
struct ReorderListTests {
    private let centers: [CGFloat] = [50, 150, 250, 350]

    /// A row of plain text with its two lines.
    private var row: CGFloat {
        let text = NTextMetrics.lineBox(NTypography.FontKey(GMTextStyles.body), lineHeight: nil).height
        return text + 2 * GMReorderListTokens.rowPaddingY + GMReorderListTokens.dropLine + 1
    }

    private func size(_ view: some View) -> CGSize {
        NSHostingController(rootView: view.fixedSize(horizontal: false, vertical: true))
            .sizeThatFits(in: CGSize(width: 300, height: 2000))
    }

    private func list(_ count: Int, maxHeight: NListBoxMaxHeight = .none) -> some View {
        NReorderList(
            items: Array(0..<count), itemKey: { "\($0)" }, label: "Rows", onReorder: { _, _ in }, maxHeight: maxHeight
        ) { index, _ in
            NText("row \(index)")
        }
    }

    @Test("the slot under the pointer, moving up or down")
    func dropIndex() {
        #expect(NReorder.dropIndex(centers: centers, position: 10, from: 2) == 0)
        #expect(NReorder.dropIndex(centers: centers, position: 200, from: 0) == 1)
        #expect(NReorder.dropIndex(centers: centers, position: 400, from: 0) == 3)
        #expect(NReorder.dropIndex(centers: centers, position: 260, from: 2) == 2)
        #expect(NReorder.dropIndex(centers: [], position: 10, from: 0) == 0)
    }

    @Test("one item moves and the rest keep their order")
    func movedItems() {
        #expect(NReorder.movedItems(["a", "b", "c", "d"], from: 0, to: 2) == ["b", "c", "a", "d"])
        #expect(NReorder.movedItems(["a", "b", "c"], from: 2, to: 0) == ["c", "a", "b"])
        #expect(NReorder.movedItems(["a", "b"], from: 1, to: 1) == ["a", "b"])
        #expect(NReorder.movedItems(["a"], from: 5, to: 0) == ["a"])
    }

    @Test("a drag scrolls near the edges, faster closer to them, and stops far off")
    func dragScroll() {
        let step = { (pointer: CGFloat) in NDragScroll.step(pointer: pointer, top: 100, bottom: 500) }
        #expect(step(300) == 0)
        #expect(step(105) < 0)
        #expect(step(495) > 0)
        #expect(step(100) < step(100 + NDragScroll.edge - 4))
        #expect(step(100) == -NDragScroll.maxStep)
        #expect(step(40) == 0)
    }

    @Test("the drop line is above the target, below it when the row moves down, and nowhere while it stays")
    func dropLine() {
        #expect(NReorderDrag(from: 1, to: 1).line == nil)
        #expect(NReorderDrag(from: 2, to: 0).line == 0)
        #expect(NReorderDrag(from: 0, to: 2).line == 3)
    }

    @Test("it is as tall as its rows, their lines and its border, and scrolls past its most")
    func height() {
        let around = GMReorderListTokens.dropLine + 2
        #expect(size(list(0)) == CGSize(width: 300, height: around))
        #expect(size(list(3)).height == 3 * row + around)
        #expect(size(list(40, maxHeight: .small)).height == GMViewHeight.small)
        #expect(size(list(1, maxHeight: .small)).height == row + around)
    }

    @Test("a heading and a detail add their height, and nothing when a row has none")
    func parts() {
        let view = NReorderList(
            items: [0, 1], itemKey: { "\($0)" }, label: "Rows", onReorder: { _, _ in }
        ) { index, _ in
            NText("row \(index)")
        } heading: { index, _ in
            if index == 0 {
                Color.clear.frame(height: 20)
            }
        } detail: { index, _ in
            if index == 1 {
                Color.clear.frame(height: 30)
            }
        }
        #expect(size(view).height == size(list(2)).height + 50)
    }

    @Test("a detail's height keeps the fraction of its text area, which SwiftUI rounds up")
    func exactHeight() {
        #expect(NReorderListRows.exact(74.5, bottom: 70.25) == 74.25)
        #expect(NReorderListRows.exact(75, bottom: 70.75) == 74.75)
        #expect(NReorderListRows.exact(74, bottom: 70) == 74)
        #expect(NReorderListRows.exact(30.5, bottom: nil) == 30.5)
    }

    @Test("a press finds its row, not a line, a detail or a heading")
    func hits() {
        let core = NReorderCore()
        core.places = [
            NReorderPlace(top: 21, height: 27, row: 24), NReorderPlace(top: 48, height: 57, row: 24),
        ]
        #expect(core.row(at: 10) == nil)
        #expect(core.row(at: 22) == nil)
        #expect(core.row(at: 23) == 0)
        #expect(core.row(at: 47.5) == nil)
        #expect(core.row(at: 60) == 1)
        #expect(core.row(at: 80) == nil)
        #expect(core.places[1].center == 76.5)
    }
}
