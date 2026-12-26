import AppKit
import SwiftUI

/// What a list is: a pick list, a tree, or a plain list with no selection.
public enum NListRole: String, CaseIterable, Sendable {
    case listbox, tree, list
}

/// What a list's row builder is told about its row.
public struct NListRowState: Equatable, Sendable {
    public let index: Int
    public let selected: Bool
    public let current: Bool
}

/// The keyboard and selection around rows: a listbox, a tree or a plain list, the Swift side of ui/web `List`
/// (docs/components/List.md). `row` draws an item's row (`NRow`, `NFileRow`, `NSidebarRow`) with the state it gets.
/// Arrows, Home, End and the page keys move, Return or a double click calls `onActivate`, Left and Right fold tree
/// rows, `multiple` selects several. The rows inside light up under the pointer and, while the list has the keyboard,
/// show the strong selected color.
///
/// The rows are one layout, drawn in a scroll view only once they do not fit (a scroll view is an AppKit view and
/// costs many times the rows). `virtual` draws only the rows around those in view, and takes its parent's height
/// unless `height` sets one; give it the rows' own height, as a row does not stretch to it.
///
/// Where the web passes DOM objects: `field` is an `NListField`, `focus()` and `reveal()` are on `NListControl`
/// (`control(_:)`), `onActivate` reads `NSEvent.modifierFlags` for Shift or Cmd, `onKeyDown` returns `.handled` to keep
/// a key from the list, and `onContextMenu` gets the spot in the window (from its top left) and whether a key asked.
public struct NList<Item, Row: View, Empty: View>: View {
    private let items: [Item]
    private let label: String
    private let role: NListRole
    private let plan: NListPlan
    private let field: NListField?
    private let follow: Bool
    private let onNearEnd: (() -> Void)?
    private let actions: NListActions<Item>
    private let row: (Item, NListRowState) -> Row
    private let empty: Empty
    private var controller: NListControl?
    private var run: ((Range<Int>, @escaping (Int) -> Bool) -> AnyView)?
    /// What it keeps, in one state: SwiftUI pays for each one.
    private struct Kept {
        let core: NListCore
        /// The rows did not fit once: they are in a scroll view from then on.
        var scrolls: Bool = false
        /// The list was used with the keyboard, so rows may have to scroll into view.
        var used: Bool = false
    }

    @State private var kept = Kept(core: NListCore())
    private var core: NListCore { kept.core }
    private var scrolls: Bool { get { kept.scrolls } nonmutating set { kept.scrolls = newValue } }
    private var used: Bool { get { kept.used } nonmutating set { kept.used = newValue } }
    @FocusState private var focused: Bool

    public init(
        items: [Item], itemKey: (Item) -> String, label: String, role: NListRole = .listbox,
        selected: Binding<String?> = .constant(nil), selection: Binding<[String]> = .constant([]),
        multiple: Bool = false, skip: ((Item) -> Bool)? = nil, level: ((Item) -> Int)? = nil,
        expanded: ((Item) -> Bool?)? = nil, height: NViewHeight = .auto, virtual: NRowHeight? = nil,
        measure: Bool = false, field: NListField? = nil, fieldKeys: NListFieldKeys = .enter, follow: Bool = false,
        clickActivates: Bool = false, onSelect: ((Item) -> Void)? = nil, onActivate: ((Item) -> Void)? = nil,
        onToggle: ((Item, Bool) -> Void)? = nil, onContextMenu: ((Item, CGPoint, Bool) -> Void)? = nil,
        onKeyDown: ((KeyPress, Bool) -> KeyPress.Result)? = nil, onNearEnd: (() -> Void)? = nil,
        @ViewBuilder row: @escaping (Item, NListRowState) -> Row, @ViewBuilder empty: () -> Empty
    ) {
        let keys = items.map(itemKey)
        self.items = items
        self.label = label
        self.role = role
        self.field = field
        self.follow = follow
        self.onNearEnd = onNearEnd
        self.row = row
        self.empty = empty()
        plan = NListPlan(
            keys: keys, rowHeight: virtual?.points, measures: virtual != nil && measure, cap: height.points,
            fills: height == .fill || (virtual != nil && height == .auto))
        actions = NListActions(
            items: items, keys: keys, tree: role == .tree, multiple: multiple,
            drives: role != .list && field != nil && fieldKeys == .drive, fieldKeys: fieldKeys,
            clickActivates: clickActivates, selected: selected, selection: selection, skip: skip, level: level,
            expanded: expanded, onSelect: onSelect, onActivate: onActivate, onToggle: onToggle,
            onContextMenu: onContextMenu, onKeyDown: onKeyDown)
    }

    /// The list with one view for all the rows drawn at a time, in place of one each: for a virtual list whose rows
    /// are only words. It gets their places and which are selected, and fills their box.
    func drawing(_ run: @escaping (Range<Int>, @escaping (Int) -> Bool) -> AnyView) -> Self {
        var list = self
        list.run = run
        return list
    }

    /// The list with its `focus()` and `reveal()` in `control`.
    public func control(_ control: NListControl) -> Self {
        var list = self
        list.controller = control
        return list
    }

    private var interactive: Bool { role != .list }

    public var body: some View {
        let actions = wired()
        return keyboard(actions)
            .layoutValue(key: NStackGrows.self, value: plan.fills)
            .layoutValue(key: NStackShrinks.self, value: plan.fills)
            .accessibilityElement(children: .contain)
            .accessibilityLabel(label)
    }

    /// The actions with this body's `core`, which in turn gets what the rows, the field and the scroll call.
    private func wired() -> NListActions<Item> {
        var actions = actions
        actions.core = core
        let current = actions.currentKey
        core.driven = actions.drives
        core.follow = follow
        core.onNearEnd = onNearEnd
        core.current = plan.measures ? current.flatMap { plan.keys.firstIndex(of: $0) } : nil
        if let spans = plan.spans(core) {
            core.spans = spans
        }
        let (focus, wake) = ($focused, $kept.used)
        core.takeFocus = { focus.wrappedValue = true }
        core.press = { [actions] spot in
            actions.press(at: spot.y, clicks: NListCore.clicks, modifiers: NSEvent.modifierFlags)
        }
        core.fieldKey = { [actions] press in
            wake.wrappedValue = true
            return actions.key(press, fromField: true)
        }
        core.fieldInput = { [actions] input in
            wake.wrappedValue = true
            return actions.handle(input, fromField: true)
        }
        if interactive {
            field?.core = core
        }
        if let controller {
            let keys = plan.keys
            controller.core = core
            controller.index = { key in keys.firstIndex(of: key) }
        }
        return actions
    }

    /// The list with its keys and its focus; a plain list has neither.
    @ViewBuilder
    private func keyboard(_ actions: NListActions<Item>) -> some View {
        if interactive {
            content(actions)
                .focusable(!actions.drives, interactions: .edit)
                .focusEffectDisabled()
                .focused($focused)
                .onKeyPress(phases: [.down, .repeat]) { press in actions.key(press, fromField: false) }
                .onCommand(#selector(NSText.selectAll(_:)), perform: actions.multiple ? { actions.selectAll() } : nil)
                .onChange(of: NListWatched(focused: focused, current: actions.currentKey), initial: true) { _, now in
                    if now.focused {
                        used = true
                    }
                    // A driving field always has a row highlighted, like a combobox.
                    if actions.drives, actions.selected.wrappedValue != now.current {
                        actions.selected.wrappedValue = now.current
                    }
                }
        } else {
            content(actions)
        }
    }

    @ViewBuilder
    private func content(_ actions: NListActions<Item>) -> some View {
        if items.isEmpty {
            NStackLayout(axis: .vertical, spacing: 0, align: .stretch, justify: .start, fills: plan.fills) { empty }
        } else if scrolls || plan.startsScrolling(core.spans) {
            NListScroller(core: core, plan: plan, onMenu: menu(actions)) { shown in
                rows(shown, actions, overflow: nil)
            }
        } else {
            rows(0..<items.count, actions, overflow: NOptionListOverflow(scrolls: $kept.scrolls))
                .overlay {
                    if used || actions.onContextMenu != nil {
                        NListHost(core: core, onMenu: menu(actions))
                    }
                }
        }
    }

    private func menu(_ actions: NListActions<Item>) -> (@MainActor (CGPoint, CGPoint) -> Void)? {
        guard interactive, actions.onContextMenu != nil else {
            return nil
        }
        return { spot, inWindow in actions.rightClick(at: spot.y, inWindow: inWindow) }
    }

    @ViewBuilder
    private func rows(
        _ shown: Range<Int>, _ actions: NListActions<Item>, overflow: NOptionListOverflow?
    ) -> some View {
        let laid = NListRows(core: core, plan: plan, first: shown.lowerBound, overflow: overflow) {
            let current = actions.currentKey
            let picked = actions.multiple ? Set(actions.selection.wrappedValue) : []
            let isSelected = { (key: String) in
                interactive && (actions.multiple ? picked.contains(key) : current == key)
            }
            if let run {
                run(shown, { isSelected(plan.keys[$0]) })
                    .layoutValue(key: NListIndex.self, value: shown.lowerBound)
                    .layoutValue(key: NListRun.self, value: shown.count)
            } else {
                ForEach(shown.map { NListSlot(index: $0, id: plan.keys[$0]) }) { slot in
                    let state = NListRowState(
                        index: slot.index, selected: isSelected(slot.id), current: current == slot.id)
                    row(items[slot.index], state)
                        .layoutValue(key: NListIndex.self, value: slot.index)
                }
            }
        }
        if interactive {
            laid
                .contentShape(Rectangle())
                .onTapGesture(coordinateSpace: .local) { spot in core.press?(spot) }
                .coordinateSpace(.named(NListCore.space))
                .environment(\.nibtreeList, core)
        } else {
            laid
        }
    }
}

extension NList where Empty == EmptyView {
    /// A list that shows nothing when it has no items.
    public init(
        items: [Item], itemKey: (Item) -> String, label: String, role: NListRole = .listbox,
        selected: Binding<String?> = .constant(nil), selection: Binding<[String]> = .constant([]),
        multiple: Bool = false, skip: ((Item) -> Bool)? = nil, level: ((Item) -> Int)? = nil,
        expanded: ((Item) -> Bool?)? = nil, height: NViewHeight = .auto, virtual: NRowHeight? = nil,
        measure: Bool = false, field: NListField? = nil, fieldKeys: NListFieldKeys = .enter, follow: Bool = false,
        clickActivates: Bool = false, onSelect: ((Item) -> Void)? = nil, onActivate: ((Item) -> Void)? = nil,
        onToggle: ((Item, Bool) -> Void)? = nil, onContextMenu: ((Item, CGPoint, Bool) -> Void)? = nil,
        onKeyDown: ((KeyPress, Bool) -> KeyPress.Result)? = nil, onNearEnd: (() -> Void)? = nil,
        @ViewBuilder row: @escaping (Item, NListRowState) -> Row
    ) {
        self.init(
            items: items, itemKey: itemKey, label: label, role: role, selected: selected, selection: selection,
            multiple: multiple, skip: skip, level: level, expanded: expanded, height: height, virtual: virtual,
            measure: measure, field: field, fieldKeys: fieldKeys, follow: follow, clickActivates: clickActivates,
            onSelect: onSelect, onActivate: onActivate, onToggle: onToggle, onContextMenu: onContextMenu,
            onKeyDown: onKeyDown, onNearEnd: onNearEnd, row: row
        ) { EmptyView() }
    }
}
