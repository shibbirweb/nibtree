import AppKit
import NibtreeTokens
import SwiftUI
import Testing

@testable import NibtreeUI

/// NVirtualList around its rows: which it draws, its size, when it scrolls, and where a kept row lands.
@Suite("VirtualList")
@MainActor
struct VirtualListTests {
    private func list(_ count: Int, rowHeight: NRowHeight = .normal, height: NViewHeight = .fill) -> some View {
        NVirtualList(items: Array(0..<count), rowHeight: rowHeight, label: "Rows", height: height) { number, _ in
            NRow { NText("row \(number)") }
        }
    }

    private func size(_ view: some View, room: CGFloat = 1000) -> CGSize {
        NSHostingController(rootView: view).sizeThatFits(in: CGSize(width: 300, height: room))
    }

    @Test("draws the rows in view plus the overscan, within the list")
    func window() {
        let spans = NVirtualListLook(count: 1000, rowHeight: 24, height: nil).spans
        #expect(spans.window(top: 0, height: 239, overscan: 2) == 0..<12)
        #expect(spans.window(top: 2400, height: 239, overscan: 2) == 98..<112)
        #expect(spans.window(top: 23_900, height: 240, overscan: 2) == 993..<1000)
        #expect(NVirtualListLook(count: 0, rowHeight: 24, height: nil).spans.window(top: 0, height: 240).isEmpty)
    }

    @Test("a set height holds however few the rows are")
    func setHeight() {
        #expect(size(list(3, height: .small)) == CGSize(width: 300, height: GMViewHeight.small))
        #expect(size(list(0, height: .medium)).height == GMViewHeight.medium)
        #expect(size(list(5000, height: .large)).height == GMViewHeight.large)
    }

    @Test("without one it fills its parent, or is as tall as its rows when the parent leaves it open")
    func fills() {
        #expect(size(list(3), room: 200).height == 200)
        #expect(size(list(5000), room: 200).height == 200)
        let loose = list(3, rowHeight: .comfortable).fixedSize(horizontal: false, vertical: true)
        #expect(size(loose).height == 3 * GMRowHeight.comfortable)
    }

    @Test("in a stack it gives way to what stands below it")
    func shrinks() {
        let stack = NStack(gap: .none, grow: true) {
            list(40)
            NRow { NText("below") }
        }
        #expect(size(stack, room: 200).height == 200)
    }

    @Test("it scrolls from the start when it is long or taller than its set height")
    func startsScrolling() {
        let starts = { (count: Int, height: CGFloat?) in
            NVirtualListLook(count: count, rowHeight: 24, height: height).startsScrolling
        }
        #expect(starts(51, nil))
        #expect(!starts(50, nil))
        #expect(starts(7, 160))
        #expect(!starts(6, 160))
    }

    @Test("a kept row out of view lands at the edge or in the middle; one in view stays")
    func kept() {
        let to = { (index: Int, current: CGFloat, place: NRevealPlace) in
            NRowSpans.scroll(
                toShow: CGFloat(index) * 24, CGFloat(index + 1) * 24, from: current, height: 240, place: place,
                onlyHidden: true)
        }
        #expect(to(2, 100, .nearest) == 48)
        #expect(to(20, 100, .nearest) == 264)
        #expect(to(6, 100, .nearest) == nil)
        #expect(to(50, 0, .center) == 1092)
        #expect(to(2, 0, .center) == nil)
        #expect(to(1, 200, .center) == 0)
    }
}
