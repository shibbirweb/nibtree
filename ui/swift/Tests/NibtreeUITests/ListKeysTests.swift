import CoreGraphics
import Testing

@testable import NibtreeUI

/// List.svelte's pure logic: its keys (logic/listKeys.ts, listNav.ts, listField.ts), selecting rows (treeSelect.ts) and
/// which rows are in view (rowOffsets.ts, virtualWindow.ts, listScroll.ts).
@Suite("List logic")
struct ListKeysTests {
    private func heading(_ index: Int) -> Bool { index == 0 || index == 4 }

    private func next(_ current: Int?, _ step: NListStep, count: Int = 8) -> Int? {
        NListKeys.next(from: current, step, count: count, skip: heading)
    }

    private func state(_ current: Int?) -> NListState {
        NListState(current: current, count: 5, skip: { $0 == 0 })
    }

    @Test("steps pass over headings and stop at the ends")
    func steps() {
        #expect(next(3, .down) == 5)
        #expect(next(5, .up) == 3)
        #expect(next(7, .down) == 7)
        #expect(next(1, .up) == 1)
    }

    @Test("with no current row every key but End starts at the first row that can be picked")
    func start() {
        #expect(next(nil, .down) == 1)
        #expect(next(nil, .up) == 1)
        #expect(next(nil, .end) == 7)
        #expect(next(6, .home) == 1)
    }

    @Test("a page is ten rows, within the list; no row to pick moves nowhere")
    func pages() {
        #expect(NListKeys.next(from: 0, .pageDown, count: 30, skip: { _ in false }) == 10)
        #expect(NListKeys.next(from: 25, .pageDown, count: 30, skip: { _ in false }) == 29)
        #expect(NListKeys.next(from: 3, .pageUp, count: 30, skip: { _ in false }) == 0)
        #expect(NListKeys.next(from: nil, .down, count: 2, skip: { _ in true }) == nil)
        #expect(NListKeys.next(from: nil, .down, count: 0, skip: { _ in false }) == nil)
    }

    @Test("Left and Right fold a tree row, or move to its parent or first child")
    func tree() {
        let levels = [0, 1, 2, 1, 0]
        let command = { (key: NListInput.Key, current: Int, open: Bool?) in
            NListKeys.command(
                NListInput(key: key),
                NListState(current: current, count: 5, tree: true, level: { levels[$0] }, expanded: { _ in open }))
        }
        #expect(command(.right, 0, false) == .toggle(0, open: true))
        #expect(command(.right, 0, true) == .move(1, range: false))
        #expect(command(.right, 3, nil) == nil)
        #expect(command(.right, 4, true) == nil)
        #expect(command(.left, 1, true) == .toggle(1, open: false))
        #expect(command(.left, 2, nil) == .move(1, range: false))
        #expect(command(.left, 0, false) == nil)
    }

    @Test("Return opens, Shift extends and Cmd+A selects all only with multiple, Shift+F10 opens the menu")
    func commands() {
        var several = state(1)
        several.multiple = true
        #expect(NListKeys.command(NListInput(key: .enter), state(2)) == .activate(2))
        #expect(NListKeys.command(NListInput(key: .enter), state(nil)) == nil)
        #expect(NListKeys.command(NListInput(key: .step(.down), shift: true), several) == .move(2, range: true))
        #expect(NListKeys.command(NListInput(key: .letter("a"), command: true), several) == .selectAll)
        #expect(NListKeys.command(NListInput(key: .letter("a"), command: true), state(1)) == nil)
        #expect(NListKeys.command(NListInput(key: .f10, shift: true), state(1)) == .menu(1))
        #expect(NListKeys.command(NListInput(key: .f10), state(1)) == nil)
        #expect(NListKeys.command(NListInput(key: .menu), state(3)) == .menu(3))
    }

    @Test("a field moves the focus into the list, or drives it and keeps the focus")
    func field() {
        let down = NListInput(key: .step(.down))
        #expect(NListKeys.fieldCommand(down, .enter, state(nil)) == .enter(1))
        #expect(NListKeys.fieldCommand(NListInput(key: .enter), .enter, state(3)) == .enter(nil))
        #expect(NListKeys.fieldCommand(down, .drive, state(1)) == .move(2, range: false))
        #expect(NListKeys.fieldCommand(NListInput(key: .step(.home)), .drive, state(1)) == nil)
        #expect(NListKeys.fieldCommand(NListInput(key: .enter), .drive, state(nil)) == nil)
        #expect(NListKeys.fieldCommand(NListInput(key: .enter, shift: true), .drive, state(1)) == .activate(1))
        let controlN = NListInput(key: .letter("n"), control: true)
        #expect(NListKeys.fieldCommand(controlN, .drive, state(1)) == .move(2, range: false))
        #expect(NListKeys.fieldCommand(controlN, .enter, state(1)) == nil)
    }

    @Test("a driven list highlights its current row while listed, else the first")
    func driven() {
        #expect(NListKeys.driven("b", pickable: ["a", "b"]) == "b")
        #expect(NListKeys.driven("gone", pickable: ["a", "b"]) == "a")
        #expect(NListKeys.driven("gone", pickable: []) == nil)
    }

    @Test("a click picks one row, Cmd adds or removes one, Shift picks the range from the anchor")
    func pick() {
        let order = ["a", "b", "c", "d"]
        let one = NRowPick(ids: [], anchor: nil).picking("c", order: order, toggle: false, range: false)
        #expect(one == NRowPick(ids: ["c"], anchor: "c"))
        let range = one.picking("a", order: order, toggle: false, range: true)
        #expect(range == NRowPick(ids: ["a", "b", "c"], anchor: "c"))
        let two = one.picking("a", order: order, toggle: true, range: false)
        #expect(two == NRowPick(ids: ["c", "a"], anchor: "a"))
        #expect(two.picking("c", order: order, toggle: true, range: false).ids == ["a"])
    }

    @Test("rows know their places, whatever their heights")
    func spans() {
        let spans = NRowSpans(heights: [24, 100, 24])
        #expect(spans.count == 3)
        #expect(spans.total == 148)
        #expect(spans.index(at: 23.9) == 0)
        #expect(spans.index(at: 24) == 1)
        #expect(spans.index(at: 147) == 2)
        #expect(spans.index(at: 148) == nil)
        #expect(spans.index(at: -1) == nil)
        #expect(NRowSpans(heights: []).index(at: 0) == nil)
    }

    @Test("a long list draws the rows in view and a few around them")
    func window() {
        let even = NRowSpans.even(count: 1000, height: 20)
        #expect(even.window(top: 0, height: 100) == 0..<14)
        #expect(even.window(top: 2000, height: 100, overscan: 2) == 98..<108)
        #expect(even.window(top: 19_900, height: 100).upperBound == 1000)
        #expect(NRowSpans.even(count: 0, height: 20).window(top: 0, height: 100).isEmpty)
    }

    @Test("a row scrolls into view the least needed, or to the middle")
    func scroll() {
        let to = { (top: CGFloat, bottom: CGFloat, place: NRevealPlace) in
            NRowSpans.scroll(toShow: top, bottom, from: 100, height: 200, place: place)
        }
        #expect(to(120, 144, .nearest) == nil)
        #expect(to(50, 74, .nearest) == 50)
        #expect(to(290, 314, .nearest) == 114)
        #expect(to(500, 520, .center) == 410)
        #expect(to(0, 20, .center) == 0)
        #expect(NRowSpans.isNearEnd(top: 600, height: 200, total: 1000))
        #expect(!NRowSpans.isNearEnd(top: 500, height: 200, total: 1000))
        #expect(NRowSpans.isAtBottom(top: 797, height: 200, total: 1000))
    }
}
