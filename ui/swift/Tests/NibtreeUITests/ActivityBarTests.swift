import AppKit
import NibtreeTokens
import SwiftUI
import Testing

@testable import NibtreeUI

/// ActivityBar.svelte's column: where each entry goes, where a click lands and where a dragged icon would.
@Suite("ActivityBar")
@MainActor
struct ActivityBarTests {
    private static let entries: [NActivityEntry] = [
        item("changes"), .divider, item("branches"), .spacer, item("terminal"),
    ]

    private static func item(_ id: String) -> NActivityEntry {
        .item(NActivityItem(id: id, icon: .file, label: id))
    }

    @Test("the groups are at the top and the bottom, and a click picks the entry under it")
    func hit() {
        let plan = NActivityBarPlan(Self.entries, height: 400)
        #expect(plan.tops[0] == GMActivityBarTokens.padding)
        #expect(plan.tops[4] + plan.heights[4] == 400 - GMActivityBarTokens.padding)
        #expect(plan.line == nil)
        #expect(plan.index(at: plan.tops[0] + 1) == 0)
        #expect(plan.index(at: plan.tops[0] + plan.heights[0] + 1) == nil)
        #expect(plan.index(at: 399 - GMActivityBarTokens.padding) == 4)
    }

    @Test("the open button's tint is the accent at 12%")
    func tint() {
        #expect(NActivityBarPaint.activeShare == 0.12)
    }

    @Test("the drop position is how many middles lie above the pointer")
    func dropIndex() {
        #expect(NActivityBarPlan.dropIndex(5, middles: [20, 60, 100]) == 0)
        #expect(NActivityBarPlan.dropIndex(70, middles: [20, 60, 100]) == 2)
        #expect(NActivityBarPlan.dropIndex(500, middles: [20, 60, 100]) == 3)
        #expect(NActivityBarPlan.dropIndex(10, middles: []) == 0)
    }

    @Test("a drop anywhere on the bar lands in a group, dividers not counted")
    func targets() {
        let plan = NActivityBarPlan(Self.entries, height: 400)
        #expect(plan.target(at: 0, side: .left) == NActivityTarget(slot: .leftTop, index: 0))
        #expect(plan.target(at: 200, side: .left) == NActivityTarget(slot: .leftTop, index: 2))
        #expect(plan.target(at: 399, side: .right) == NActivityTarget(slot: .rightBottom, index: 1))
        // An empty group keeps room for an icon.
        let empty = NActivityBarPlan([Self.item("files"), .spacer], height: 400)
        #expect(empty.target(at: 399, side: .right) == NActivityTarget(slot: .rightBottom, index: 0))
        #expect(empty.target(at: 300, side: .right) == NActivityTarget(slot: .rightTop, index: 1))
    }

    @Test("the line stands where the icon would, and moves what is under it")
    func line() {
        let still = NActivityBarPlan(Self.entries, height: 400)
        let room = GMActivityBarTokens.indicator + GMActivityBarTokens.gap
        let first = NActivityBarPlan(
            Self.entries, target: NActivityTarget(slot: .leftTop, index: 0), height: 400)
        #expect(first.line == still.tops[0])
        #expect(first.tops[0] == still.tops[0] + room)
        #expect(first.tops[4] == still.tops[4])
        let second = NActivityBarPlan(
            Self.entries, target: NActivityTarget(slot: .leftTop, index: 1), height: 400)
        #expect(second.line == still.tops[2])
        let last = NActivityBarPlan(
            Self.entries, target: NActivityTarget(slot: .leftBottom, index: 1), height: 400)
        #expect(last.tops[4] == still.tops[4] - room)
        #expect(last.line == 400 - GMActivityBarTokens.padding - GMActivityBarTokens.indicator)
    }

    private func drag(height: CGFloat = 400) -> NActivityDrag {
        let drag = NActivityDrag()
        for (side, x) in [(NActivityBarSide.left, 0.0), (.right, 956)] {
            let box = NActivityBarBox()
            box.frame = CGRect(x: x, y: 44, width: 44, height: height)
            box.entries = Self.entries
            drag.add(box, side: side)
        }
        return drag
    }

    @Test("an icon goes from one bar to the other, and nowhere between them")
    func across() throws {
        let drag = drag()
        drag.move("changes", to: CGPoint(x: 970, y: 443))
        #expect(drag.id == "changes")
        #expect(drag.target(in: .left) == nil)
        #expect(drag.target(in: .right)?.slot == .rightBottom)
        let drop = try #require(drag.drop())
        #expect(drop.id == "changes")
        #expect(drop.target == NActivityTarget(slot: .rightBottom, index: 1))
        #expect(drag.id == nil)
        drag.move("changes", to: CGPoint(x: 500, y: 200))
        #expect(drag.id == "changes")
        #expect(drag.drop() == nil)
    }

    @Test("Escape ends a drag until the pointer goes up")
    func escape() {
        let drag = drag()
        #expect(!drag.cancel())
        drag.move("changes", to: CGPoint(x: 10, y: 60))
        #expect(drag.cancel())
        drag.move("changes", to: CGPoint(x: 10, y: 100))
        #expect(drag.id == nil)
        #expect(drag.drop() == nil)
        drag.move("changes", to: CGPoint(x: 10, y: 60))
        #expect(drag.id == "changes")
        drag.abandon()
        #expect(drag.id == nil)
    }
}
