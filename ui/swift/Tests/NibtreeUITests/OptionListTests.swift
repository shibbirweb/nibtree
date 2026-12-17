import CoreGraphics
import NibtreeTokens
import Testing

@testable import NibtreeUI

/// OptionList.svelte's keys (logic/optionMove.ts), its group labels and rows, and where a click lands.
@Suite("OptionList")
@MainActor
struct OptionListTests {
    @Test("the arrows step and stop at the ends; with none picked, Down picks the first and Up the last")
    func arrows() {
        #expect(NOptionMove.next(from: 1, key: .down, count: 3) == 2)
        #expect(NOptionMove.next(from: 2, key: .down, count: 3) == 2)
        #expect(NOptionMove.next(from: 0, key: .up, count: 3) == 0)
        #expect(NOptionMove.next(from: -1, key: .down, count: 3) == 0)
        #expect(NOptionMove.next(from: -1, key: .up, count: 3) == 2)
    }

    @Test("Home and End go to the ends, the page keys jump by a page and stop at the ends")
    func jumps() {
        #expect(NOptionMove.next(from: 5, key: .home, count: 20) == 0)
        #expect(NOptionMove.next(from: 5, key: .end, count: 20) == 19)
        #expect(NOptionMove.next(from: 5, key: .pageDown, count: 20) == 13)
        #expect(NOptionMove.next(from: 15, key: .pageDown, count: 20) == 19)
        #expect(NOptionMove.next(from: 5, key: .pageUp, count: 20) == 0)
        #expect(NOptionMove.next(from: 12, key: .pageUp, count: 20, pageSize: 4) == 8)
    }

    @Test("no options: no key moves")
    func empty() {
        #expect(NOptionMove.next(from: -1, key: .down, count: 0) == nil)
        #expect(NOptionMove.next(from: 0, key: .end, count: 0) == nil)
    }

    @Test("a group label is its line and padding, in capitals; an empty one is its padding only")
    func labels() {
        let look = NOptionListLook(labels: ["Dark", ""], counts: [2, 1])
        let padding = GMOptionListTokens.groupPaddingTop + GMOptionListTokens.groupPaddingBottom
        let heights = look.labelHeights(room: 300)
        #expect(look.labels[0].text == "DARK")
        #expect(heights[0] == padding + look.labels[0].line.height)
        #expect(heights[1] == padding)
    }

    @Test("each group's label sits above its rows, inside the list's padding")
    func stack() {
        let look = NOptionListLook(labels: ["Light", "Dark"], counts: [1, 2])
        let tops = look.stack(labels: [20, 20], rows: [26, 26, 26])
        let padding = GMOptionListTokens.padding
        #expect(tops.labels == [padding, padding + 46])
        #expect(tops.rows == [padding + 20, padding + 66, padding + 92])
        #expect(tops.height == padding + 118 + padding)
    }

    @Test("a click picks the row under it; a group label picks none")
    func hit() {
        let placed = NOptionListPlaced()
        placed.rowTops = [24, 70]
        placed.rowHeights = [26, 26]
        #expect(placed.index(at: 10) == nil)
        #expect(placed.index(at: 30) == 0)
        #expect(placed.index(at: 60) == nil)
        #expect(placed.index(at: 95) == 1)
    }
}
