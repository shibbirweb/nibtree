import AppKit
import NibtreeTokens
import SwiftUI
import Testing

@testable import NibtreeUI

/// NListRegion around the app's own rows: its size, its focus for the rows inside, and its active row.
@Suite("ListRegion")
@MainActor
struct ListRegionTests {
    /// What the region's callbacks were given, and the rows it made.
    private final class Log: @unchecked Sendable {
        var made: Set<Int> = []
        var shown: [String] = []
        var focused = 0
    }

    private func region(rows: Int, paddingY: NSpacing = .none) -> some View {
        NListRegion(label: "Rows", paddingY: paddingY) {
            ForEach(0..<rows, id: \.self) { index in
                NRow { NText("row \(index)") }
            }
        }
    }

    private func size(_ view: some View, room: CGFloat = 1000) -> CGSize {
        NSHostingController(rootView: view).sizeThatFits(in: CGSize(width: 300, height: room))
    }

    private func own(_ view: some View) -> CGSize {
        size(view.fixedSize(horizontal: false, vertical: true))
    }

    @Test("its own height is its rows and the padding above and under them")
    func natural() {
        let row = GMRowTokens.listHeight
        #expect(own(region(rows: 3)) == CGSize(width: 300, height: 3 * row))
        #expect(own(region(rows: 3, paddingY: .xs)).height == 3 * row + 2 * GMSpace.s2)
        #expect(own(region(rows: 0, paddingY: .lg)).height == 2 * GMSpace.s6)
        #expect(own(region(rows: 0)).height == 0)
    }

    @Test("it takes the height on offer, more or less than its rows need")
    func fills() {
        #expect(size(region(rows: 2), room: 200).height == 200)
        #expect(size(region(rows: 40), room: 200).height == 200)
    }

    @Test("a lazy region takes the height on offer and makes only the rows near it")
    func lazy() {
        let log = Log()
        let region = NListRegion(label: "Rows", paddingY: .xs) {
            ForEach(0..<2000, id: \.self) { index in
                let _ = log.made.insert(index)
                NRow { NText("row \(index)") }
            }
        }
        .lazy()
        #expect(size(region, room: 200).height == 200)
        let host = NSHostingView(rootView: region)
        host.frame = CGRect(x: 0, y: 0, width: 300, height: 200)
        host.layoutSubtreeIfNeeded()
        #expect(log.made.contains(0))
        #expect(log.made.count < 200)
    }

    @Test("the room above a section is there in a plain region and in a lazy one")
    func room() {
        let rows = NListRegion(label: "Rows") {
            NRow { NText("first") }
            NRow { NText("second") }.roomAbove(.xs)
            NRow { NText("third") }.roomAbove(.none)
        }
        #expect(own(rows).height == 3 * GMRowTokens.listHeight + GMSpace.s2)
        #expect(size(rows.lazy(), room: 200).height == 200)
    }

    /// A row of one kind or another, as an app's are.
    private struct MixedRow: View {
        let index: Int
        let log: Log

        var body: some View {
            let _ = log.made.insert(index)
            if index.isMultiple(of: 7) {
                NText("heading \(index)")
            } else {
                NRow { NText("row \(index)") }
            }
        }
    }

    @Test("a lazy region makes only the rows near it, also of rows that are one of several kinds")
    func lazyKinds() {
        let log = Log()
        let region = NListRegion(label: "Rows") {
            ForEach(0..<2000, id: \.self) { index in
                MixedRow(index: index, log: log).roomAbove(index == 7 ? .xs : .none)
            }
        }
        .lazy()
        // Under a title, as in a panel: the stack asks for its natural height.
        let host = NSHostingView(
            rootView: NStack(gap: .none, grow: true) {
                NText("Changes")
                region
            })
        host.frame = CGRect(x: 0, y: 0, width: 300, height: 200)
        host.layoutSubtreeIfNeeded()
        #expect(log.made.contains(0))
        #expect(log.made.count < 200)
    }

    @Test("in a stack it gives way to what stands below it")
    func shrinks() {
        let stack = NStack(gap: .none, grow: true) {
            region(rows: 40)
            NRow { NText("below") }
        }
        #expect(size(stack, room: 200).height == 200)
    }

    @Test("rows take the strong color while the region has the keyboard, each kind in its own role")
    func strong() {
        var values = EnvironmentValues()
        #expect(!values.nibtreeListActive)
        #expect(!values.nibtreeListFocused(in: .listbox))
        values.nibtreeRegionFocused = .listbox
        #expect(values.nibtreeListActive)
        #expect(values.nibtreeListFocused(in: .listbox))
        #expect(!values.nibtreeListFocused(in: .tree))
        values.nibtreeRegionFocused = .tree
        #expect(values.nibtreeListActive)
        #expect(values.nibtreeListFocused(in: .tree))
    }

    @Test("reveal shows the active row as it is now, and nothing without one")
    func reveal() {
        let (log, core) = (Log(), NListRegionCore())
        core.showActive()
        core.show = { log.shown.append($0) }
        core.showActive()
        #expect(log.shown.isEmpty)
        core.activeId = "first"
        core.activeId = "second"
        core.showActive()
        #expect(log.shown == ["second"])
    }

    @Test("the control gives the region the keyboard")
    func control() {
        let (log, core, control) = (Log(), NListRegionCore(), NListRegionControl())
        control.focus()
        core.takeFocus = { log.focused += 1 }
        control.core = core
        control.focus()
        #expect(log.focused == 1)
    }
}
