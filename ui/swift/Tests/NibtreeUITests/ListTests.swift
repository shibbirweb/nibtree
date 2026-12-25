import AppKit
import NibtreeTokens
import SwiftUI
import Testing

@testable import NibtreeUI

/// NList around its rows: its size, when it scrolls, and what clicks and keys do to the selection.
@Suite("List")
@MainActor
struct ListTests {
    /// What a list's bindings and callbacks changed.
    private final class Log: @unchecked Sendable {
        var selected: String?
        var selection: [String] = []
        var activated: [String] = []
        var toggled: [String] = []
    }

    private func names(_ count: Int) -> [String] { (0..<count).map { "row \($0)" } }

    private func list(_ count: Int, height: NViewHeight = .auto, virtual: NRowHeight? = nil) -> some View {
        NList(items: names(count), itemKey: { $0 }, label: "Rows", height: height, virtual: virtual) { name, state in
            NRow(selected: state.selected) { NText(name) }
        }
    }

    private func height(_ list: some View, room: CGFloat = 1000) -> CGFloat {
        NSHostingController(rootView: list).sizeThatFits(in: CGSize(width: 300, height: room)).height
    }

    /// Actions on rows 24 points tall, writing to `log`; "row 0" cannot be picked.
    private func actions(_ log: Log, core: NListCore, multiple: Bool = false) -> NListActions<String> {
        let keys = names(5)
        core.spans = .even(count: keys.count, height: 24)
        return NListActions(
            items: keys, keys: keys, multiple: multiple,
            selected: Binding(get: { log.selected }, set: { log.selected = $0 }),
            selection: Binding(get: { log.selection }, set: { log.selection = $0 }), skip: { $0 == "row 0" },
            onActivate: { log.activated.append($0) }, core: core)
    }

    @Test("a list is as tall as its rows, up to its set height")
    func heights() {
        let row = GMRowTokens.listHeight
        #expect(height(list(3)) == 3 * row)
        #expect(height(list(3, height: .small)) == 3 * row)
        #expect(height(list(40, height: .small)) == GMViewHeight.small)
        #expect(height(list(0)) == 0)
    }

    @Test("a virtual list counts on its row height, and fills its parent when no height is set")
    func virtual() {
        #expect(height(list(3, height: .medium, virtual: .normal)) == 3 * GMRowHeight.normal)
        #expect(height(list(3, virtual: .normal), room: 200) == 200)
    }

    @Test("a long virtual list scrolls from the start; other lists once their rows do not fit")
    func scrolls() {
        let plan = { (count: Int, height: CGFloat?, cap: CGFloat?) in
            NListPlan(keys: self.names(count), rowHeight: height, measures: false, cap: cap, fills: cap == nil)
        }
        #expect(plan(51, 24, nil).startsScrolling(.even(count: 51, height: 24)))
        #expect(!plan(50, 24, nil).startsScrolling(.even(count: 50, height: 24)))
        #expect(plan(20, 24, 160).startsScrolling(.even(count: 20, height: 24)))
        #expect(!plan(200, nil, 160).startsScrolling(.even(count: 200, height: 24)))
    }

    @Test("measured heights replace the estimate, and stay when their rows are no longer drawn")
    func measured() {
        let core = NListCore()
        let keys = names(4)
        #expect(core.measured(keys, estimate: 24).total == 96)
        #expect(core.measured(keys, first: 1, heights: [100], estimate: 24).total == 172)
        #expect(core.measured(keys, first: 2, heights: [24], estimate: 24).top(2) == 124)
        #expect(core.measured(Array(keys.dropFirst()), estimate: 24).top(1) == 100)
    }

    @Test("a click selects the row under it, a double click opens it, a heading does nothing")
    func clicks() {
        let (log, core) = (Log(), NListCore())
        let actions = actions(log, core: core)
        actions.press(at: 30, clicks: 1, modifiers: [])
        #expect(log.selected == "row 1")
        #expect(log.activated.isEmpty)
        actions.press(at: 50, clicks: 2, modifiers: [])
        #expect(log.activated == ["row 2"])
        actions.press(at: 5, clicks: 1, modifiers: [])
        actions.press(at: 500, clicks: 1, modifiers: [])
        #expect(log.selected == "row 2")
    }

    @Test("Cmd and Shift clicks change several rows; the anchor outlives the actions")
    func several() {
        let (log, core) = (Log(), NListCore())
        actions(log, core: core, multiple: true).press(at: 30, clicks: 1, modifiers: [])
        actions(log, core: core, multiple: true).press(at: 80, clicks: 1, modifiers: .shift)
        #expect(log.selection == ["row 1", "row 2", "row 3"])
        actions(log, core: core, multiple: true).press(at: 50, clicks: 1, modifiers: .command)
        #expect(log.selection == ["row 1", "row 3"])
        actions(log, core: core, multiple: true).selectAll()
        #expect(log.selection == ["row 1", "row 2", "row 3", "row 4"])
    }

    @Test("keys move the current row and open it; other keys are left alone")
    func keys() {
        let (log, core) = (Log(), NListCore())
        let actions = actions(log, core: core)
        #expect(actions.handle(NListInput(key: .step(.down)), fromField: false))
        #expect(log.selected == "row 1")
        #expect(actions.handle(NListInput(key: .step(.end)), fromField: false))
        #expect(actions.handle(NListInput(key: .enter), fromField: false))
        #expect(log.activated == ["row 4"])
        #expect(!actions.handle(NListInput(key: .letter("x")), fromField: false))
    }

    @Test("a driven list has a current row before one is picked")
    func driven() {
        let (log, core) = (Log(), NListCore())
        var actions = actions(log, core: core)
        #expect(actions.currentKey == nil)
        actions.drives = true
        #expect(actions.currentKey == "row 1")
        #expect(actions.isSelected("row 1"))
    }
}
