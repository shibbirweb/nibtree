import AppKit
import NibtreeTokens
import SwiftUI
import Testing

@testable import NibtreeUI

/// NListBox's height rules and the line it drops under its last child.
@Suite("ListBox")
@MainActor
struct ListBoxTests {
    private let row = GMRowTokens.listHeight

    private func box(
        rows: Int, maxHeight: NListBoxMaxHeight = .none, minHeight: NListBoxMinHeight = .none, line: Bool = false
    ) -> some View {
        NListBox(label: "Rows", maxHeight: maxHeight, minHeight: minHeight) {
            ForEach(0..<rows, id: \.self) { index in
                NRow(line: line) { NText("row \(index)") }
            }
        }
    }

    private func size(_ view: some View) -> CGSize {
        NSHostingController(rootView: view.fixedSize(horizontal: false, vertical: true))
            .sizeThatFits(in: CGSize(width: 300, height: 1000))
    }

    @Test("it is as tall as its rows and its border, and as wide as the room")
    func natural() {
        #expect(size(box(rows: 3)) == CGSize(width: 300, height: 3 * row + 2))
        #expect(size(box(rows: 0)).height == 2)
    }

    @Test("a set height keeps its rows' height with or without lines")
    func fixedRows() {
        #expect(size(box(rows: 3, line: true)).height == 3 * row + 2)
    }

    @Test("the last child's line does not count: a stack's, and an entry row's")
    func lastLine() {
        let stacks = NListBox(label: "Stacks") {
            NStack(padding: .sm, line: .bottom) { NText("one") }
            NStack(padding: .sm, line: .bottom) { NText("two") }
        }
        let plain = NListBox(label: "Stacks") {
            NStack(padding: .sm, line: .bottom) { NText("one") }
            NStack(padding: .sm) { NText("two") }
        }
        #expect(size(stacks) == size(plain))
        let entries = NListBox(label: "Entries") { NRow(size: .entry, line: true) { NText("one") } }
        let bare = NListBox(label: "Entries") { NRow(size: .entry) { NText("one") } }
        #expect(size(entries) == size(bare))
    }

    @Test("it stops growing at its most, and keeps its least")
    func limits() {
        #expect(size(box(rows: 40, maxHeight: .small)).height == GMViewHeight.small)
        #expect(size(box(rows: 1, maxHeight: .small)).height == row + 2)
        #expect(size(box(rows: 0, minHeight: .list)).height == GMListBoxTokens.minHeight)
    }

    @Test("the least wins over the most, and a parent with less room gets a shorter box")
    func look() {
        let look = NListBoxLook(most: 100, least: 120)
        #expect(look.height(rows: 500, offered: nil) == 120)
        #expect(look.leastInside == 118)
        let free = NListBoxLook(most: nil, least: nil)
        #expect(free.height(rows: 500, offered: nil) == 502)
        #expect(free.height(rows: 500, offered: .infinity) == 502)
        #expect(free.height(rows: 500, offered: 200) == 200)
        #expect(free.height(rows: 50, offered: 200) == 52)
        #expect(free.height(rows: 50, offered: 0) == 2)
        #expect(free.leastInside == 0)
    }

    @Test("the presets are the view height tokens")
    func presets() {
        #expect(NListBoxMaxHeight.none.points == nil)
        for height in NListBoxMaxHeight.allCases where height != .none {
            #expect(height.points == NViewHeight(rawValue: height.rawValue)?.points)
        }
        #expect(NListBoxMinHeight.none.points == nil)
        #expect(NListBoxMinHeight.list.points == GMListBoxTokens.minHeight)
    }
}
