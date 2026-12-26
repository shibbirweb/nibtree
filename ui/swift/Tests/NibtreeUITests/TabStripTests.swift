import CoreGraphics
import NibtreeTokens
import Testing

@testable import NibtreeUI

/// `logic/tabDrag.ts`: where a dragged tab lands, and how the strip scrolls.
@Suite("Tab drag")
struct TabDragTests {
    private let row = [
        CGRect(x: 0, y: 0, width: 100, height: 33), CGRect(x: 100, y: 0, width: 60, height: 33),
        CGRect(x: 160, y: 0, width: 80, height: 33),
    ]

    @Test("past a tab's middle the drop goes after it; in one row only x matters")
    func oneRow() {
        let gap = { (x: CGFloat) -> Int in
            NTabDrag.gap(boxes: row, at: CGPoint(x: x, y: 400), wrapped: false)
        }
        #expect(gap(-20) == 0)
        #expect(gap(49) == 0)
        #expect(gap(51) == 1)
        #expect(gap(131) == 2)
        #expect(gap(900) == 3)
        #expect(NTabDrag.gap(boxes: [], at: .zero, wrapped: true) == 0)
    }

    @Test("in wrapped rows the nearest row counts first")
    func wrappedRows() {
        let boxes = row + [CGRect(x: 0, y: 33, width: 90, height: 33)]
        #expect(NTabDrag.gap(boxes: boxes, at: CGPoint(x: 900, y: 10), wrapped: true) == 3)
        #expect(NTabDrag.gap(boxes: boxes, at: CGPoint(x: 10, y: 60), wrapped: true) == 3)
        #expect(NTabDrag.gap(boxes: boxes, at: CGPoint(x: 80, y: 60), wrapped: true) == 4)
    }

    @Test("the tab leaves its own slot first, and keeps where it was grabbed")
    func dragging() {
        var drag = NTabDrag(id: "b", from: 1, boxes: row, start: CGPoint(x: 110, y: 12))
        #expect(drag.grab == CGPoint(x: 10, y: 12))
        #expect(drag.to == 1)
        drag.gap = 3
        #expect(drag.to == 2)
        drag.gap = 0
        #expect(drag.to == 0)
        let inRow = { (x: CGFloat) -> CGPoint in
            drag.corner(at: CGPoint(x: x, y: 50), content: 240, wrapped: false)
        }
        #expect(inRow(60) == CGPoint(x: 50, y: 0))
        #expect(inRow(-30) == .zero)
        #expect(inRow(500) == CGPoint(x: 180, y: 0))
        #expect(drag.corner(at: CGPoint(x: 60, y: 50), content: 240, wrapped: true) == CGPoint(x: 50, y: 38))
    }

    @Test("a drag near an edge scrolls, faster closer to it")
    func edges() {
        #expect(NTabDrag.edgeStep(x: 200, left: 0, right: 400) == 0)
        #expect(NTabDrag.edgeStep(x: 12, left: 0, right: 400) == -6)
        #expect(NTabDrag.edgeStep(x: -50, left: 0, right: 400) == -12)
        #expect(NTabDrag.edgeStep(x: 400, left: 0, right: 400) == 12)
    }

    @Test("the wheel scrolls sideways, but not with Ctrl or Cmd held")
    func wheel() {
        #expect(NTabDrag.wheelStep(deltaX: 1, deltaY: -9, exact: true, held: false) == 9)
        #expect(NTabDrag.wheelStep(deltaX: -7, deltaY: 2, exact: true, held: false) == 7)
        #expect(NTabDrag.wheelStep(deltaX: 0, deltaY: -1, exact: false, held: false) == NTabDrag.wheelLine)
        #expect(NTabDrag.wheelStep(deltaX: 0, deltaY: -9, exact: true, held: true) == 0)
    }
}

/// TabStrip.svelte's layouts: one row, wrapped rows, a lone name.
@Suite("Tab strip")
struct TabStripTests {
    private typealias Item = NTabStripPlan.Item

    private func space(_ layout: NEditorTabLayout, _ look: NEditorTabLookStyle = .flat) -> NTabStripPlan.Space {
        NTabStripLook(layout: layout, look: look).space
    }

    private func tab(_ width: CGFloat, height: CGFloat = 33, centers: Bool = false) -> Item {
        Item(size: CGSize(width: width, height: height), centers: centers)
    }

    private let plus = Item(size: CGSize(width: 26, height: 26), margin: GMNewTabTokens.margin, centers: true)

    @Test("one row keeps every tab's width and centers the +")
    func oneRow() {
        let plan = NTabStripPlan([tab(100), tab(80), plus], in: space(.scroll), width: 120)
        #expect(plan.frames[1] == CGRect(x: 100, y: 0, width: 80, height: 33))
        #expect(plan.frames[2] == CGRect(x: 184, y: 3.5, width: 26, height: 26))
        #expect(plan.width == 214)
        #expect(plan.height == GMTabStripTokens.height - NTabStripLook.line)
    }

    @Test("what grows after the tabs takes the width left")
    func grows() {
        let spacer = Item(size: .zero, grows: true)
        let plan = NTabStripPlan([tab(100), spacer, tab(40)], in: space(.scroll), width: 300)
        #expect(plan.frames[1].width == 160)
        #expect(plan.frames[2].minX == 260)
    }

    @Test("rows wrap where a tab does not fit; rounded ones keep gaps and padding")
    func wraps() {
        let flat = NTabStripPlan([tab(100), tab(80), tab(90)], in: space(.wrap), width: 200)
        #expect(flat.frames.map(\.minY) == [0, 0, 33])
        #expect(flat.height == 66)
        let tabs = [100, 80, 90].map { tab($0, height: 26, centers: true) }
        let rounded = NTabStripPlan(tabs, in: space(.wrap, .rounded), width: 200)
        #expect(rounded.frames.map(\.minY) == [4, 4, 34])
        #expect(rounded.frames.map(\.minX) == [6, 108, 6])
        #expect(rounded.height == 64)
    }

    @Test("an empty strip keeps its height")
    func empty() {
        for layout in NEditorTabLayout.allCases {
            #expect(NTabStripPlan([], in: space(layout), width: 200).height == 33)
        }
        #expect(NTabStripPlan([plus], in: space(.wrap), width: 200).frames[0].minY == 3.5)
    }

    @Test("a lone name is centered, and gives way in a narrow strip")
    func single() {
        let name = Item(size: CGSize(width: 100, height: 33), shrinks: true)
        #expect(NTabStripPlan([name], in: space(.single), width: 300).frames[0].minX == 100)
        let narrow = NTabStripPlan([name, plus], in: space(.single), width: 94)
        #expect(narrow.frames[0].width == 60)
        #expect(narrow.frames[1].minX == 64)
    }

    @Test("a new active tab comes into view once; the user can scroll away from it")
    func reveals() {
        let core = NTabStripCore()
        let boxes = [CGRect(x: 0, y: 0, width: 150, height: 33), CGRect(x: 150, y: 0, width: 150, height: 33)]
        let place = { (active: String?) in
            core.placed(ids: ["a", "b"], boxes: boxes, width: 200, content: 300, active: active, scrolls: true)
        }
        place("b")
        #expect(core.offset == 100)
        #expect(core.tab(at: CGPoint(x: 60, y: 10)) == 1)
        #expect(core.scroll(by: -500))
        #expect(!core.scroll(by: -1))
        place("b")
        #expect(core.offset == 0)
        place("a")
        place("b")
        #expect(core.offset == 100)
    }

    @Test("a press on the close button is not one on the tab")
    func close() {
        let box = NTabStripLook(layout: .scroll, look: .flat).close(in: CGRect(x: 100, y: 0, width: 120, height: 33))
        #expect(box.width == GMTabStripTokens.closeSize)
        #expect(box.maxX == 220 - NEditorTabLook.border - GMSpace.s2)
        #expect(box.midY == 16.5)
    }
}

/// Where the Tab key goes in a strip, as between the web's buttons.
@Suite("Tab strip keyboard")
struct TabStripKeyboardTests {
    /// Every spot in order until the focus leaves: the tab's id, with "x" for its close button.
    private func walk(_ tabIds: [String], closes: Bool, backward: Bool = false) -> [String] {
        var walked: [String] = []
        var spot: NTabStripSpot?
        while let next = NTabStripSpot.next(after: spot, in: tabIds, closes: closes, backward: backward),
            walked.count < 20
        {
            walked.append(next.tabId + (next.part == .close ? "x" : ""))
            spot = next
        }
        return walked
    }

    @Test("each name, then its close button, and out at both ends")
    func order() {
        #expect(walk(["a", "b"], closes: true) == ["a", "ax", "b", "bx"])
        #expect(walk(["a", "b"], closes: true, backward: true) == ["bx", "b", "ax", "a"])
        #expect(walk(["a", "b"], closes: false) == ["a", "b"])
        #expect(walk([], closes: true) == [])
    }

    @Test("starts again when its tab closed")
    func gone() {
        let spot = NTabStripSpot(tabId: "gone", part: .close)
        let next = NTabStripSpot.next(after: spot, in: ["a", "b"], closes: true, backward: false)
        #expect(next == NTabStripSpot(tabId: "a", part: .name))
    }

    @Test("a tab out of sight is scrolled into view")
    func reveals() {
        let core = NTabStripCore()
        let boxes = [CGRect(x: 0, y: 0, width: 150, height: 33), CGRect(x: 150, y: 0, width: 150, height: 33)]
        core.placed(ids: ["a", "b"], boxes: boxes, width: 200, content: 300, active: "a", scrolls: true)
        #expect(!core.reveal("a"))
        #expect(core.reveal("b"))
        #expect(core.offset == 100)
        #expect(!core.reveal("gone"))
    }

    @Test("the ring goes around the name's button, not the close button")
    @MainActor
    func ring() {
        let look = NEditorTabLook(
            tab: NEditorTabData(id: "a", label: "main.rs"), active: true, focused: true, layout: .wrap, look: .flat,
            lifted: false, closable: true)
        let box = look.nameBox(in: CGSize(width: 120, height: 34), reach: 0)
        #expect(box.minX == 0)
        #expect(box.maxX == 120 - NEditorTabLook.border - GMSpace.s2 - GMTabStripTokens.closeSize)
        #expect(box.height == 33)
    }
}
