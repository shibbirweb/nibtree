import AppKit
import NibtreeTokens
import SwiftUI

/// What a drag starts from: the row's grip only, or anywhere on the row but its controls.
public enum NReorderDragBy: String, CaseIterable, Sendable {
    case grip, row
}

/// Rows the user puts in order by dragging, like Interactive Rebase's commits: the Swift side of ui/web `ReorderList`
/// (docs/components/ReorderList.md). A line shows where the row will land; `canDrop` can refuse a place. Near the
/// list's edges a drag scrolls it; Escape cancels the drag. Up and Down move between rows, Option+Up and Option+Down
/// move the focused row and the focus goes with it; other keys go to `onKey`, which returns `.handled` for one it
/// used. Keys typed in a control inside a row stay there. `row` draws a row after its grip, `heading` above it (a
/// group's title) and `detail` under it (a message box), both outside the dragged part. A row's views stand in a line
/// as in an `NStack`: put long words in a growing one. `NReorder.movedItems` gives `onReorder` the new order.
///
/// One layout places everything and one canvas draws the lines, the grips and the focused row, in a scroll view only
/// once the rows do not fit (a scroll view is an AppKit view and costs many times the rows); it stays one after that.
/// The canvas also has the keyboard, beside the rows and not around them, so a control's keys never reach it. The
/// list is one Tab stop, like a macOS list; on the web each row is one.
public struct NReorderList<Item, Row: View, Heading: View, Detail: View>: View {
    private let items: [Item]
    private let keys: [String]
    private let label: String
    private let onReorder: (Int, Int) -> Void
    private let rowLabel: ((Item) -> String)?
    private let canDrop: ((Int, Int) -> Bool)?
    private let dragBy: NReorderDragBy
    private let onKey: ((KeyPress, Int) -> KeyPress.Result)?
    private let look: NReorderListLook
    private let row: (Item, Int) -> Row
    private let heading: (Item, Int) -> Heading
    private let detail: (Item, Int) -> Detail
    @State private var core = NReorderCore()
    @State private var drag: NReorderDrag?
    /// The key of the row the keyboard is on; the first row until one is picked.
    @State private var current: String?
    @State private var scrolls = false
    @FocusState private var focused: Bool

    public init(
        items: [Item], itemKey: (Item) -> String, label: String, onReorder: @escaping (Int, Int) -> Void,
        rowLabel: ((Item) -> String)? = nil, canDrop: ((Int, Int) -> Bool)? = nil, dragBy: NReorderDragBy = .grip,
        maxHeight: NListBoxMaxHeight = .none, onKey: ((KeyPress, Int) -> KeyPress.Result)? = nil,
        @ViewBuilder row: @escaping (Item, Int) -> Row, @ViewBuilder heading: @escaping (Item, Int) -> Heading,
        @ViewBuilder detail: @escaping (Item, Int) -> Detail
    ) {
        self.items = items
        keys = items.map(itemKey)
        self.label = label
        self.onReorder = onReorder
        self.rowLabel = rowLabel
        self.canDrop = canDrop
        self.dragBy = dragBy
        self.onKey = onKey
        look = NReorderListLook(count: items.count, most: maxHeight.points)
        self.row = row
        self.heading = heading
        self.detail = detail
    }

    private struct Slot: Identifiable {
        let id: String
        let index: Int
    }

    private var currentIndex: Int { current.flatMap { keys.firstIndex(of: $0) } ?? 0 }

    public var body: some View {
        if items.isEmpty {
            // Nothing to order, to point at or to give the keyboard: only the box.
            NReorderListRows(look: look, core: core, overflow: NOptionListOverflow(scrolls: $scrolls)) {
                NListBoxFace()
            }
            .accessibilityElement(children: .contain)
            .accessibilityLabel(label)
        } else {
            filled
        }
    }

    private var filled: some View {
        list
            .clipShape(NListBoxInside())
            .background { NListBoxFace() }
            .onDisappear {
                stop()
                core.point(nil)
            }
            .accessibilityElement(children: .contain)
            .accessibilityLabel(label)
    }

    @ViewBuilder
    private var list: some View {
        if scrolls {
            NListBoxRows(look: look.box, part: .frame) {
                ScrollView(.vertical) {
                    rows(overflow: nil).overlay { NListHost(core: core.list) }
                }
            }
        } else {
            rows(overflow: NOptionListOverflow(scrolls: $scrolls))
        }
    }

    private func rows(overflow: NOptionListOverflow?) -> some View {
        let slots = keys.enumerated().map { Slot(id: $0.element, index: $0.offset) }
        return NReorderListRows(look: look, core: core, overflow: overflow) {
            face(inset: overflow == nil ? 0 : NListBoxLook.border)
            ForEach(slots) { slot in
                heading(items[slot.index], slot.index)
                    .layoutValue(key: NReorderPart.self, value: .heading(slot.index))
                row(items[slot.index], slot.index)
                    .opacity(drag?.from == slot.index ? NReorderListLook.liftedOpacity : 1)
                    .layoutValue(key: NReorderPart.self, value: .row(slot.index))
                detail(items[slot.index], slot.index)
                    .layoutValue(key: NReorderPart.self, value: .detail(slot.index))
            }
        }
        .contentShape(Rectangle())
        .onTapGesture(coordinateSpace: .local) { spot in
            if let index = core.row(at: spot.y) {
                focus(index)
            }
        }
        .gesture(
            DragGesture(minimumDistance: 1)
                .onChanged { dragged($0) }
                .onEnded { _ in dropped() }
        )
        .onContinuousHover { phase in hovered(phase) }
    }

    /// Everything of the rows but their own views, and the list's keyboard.
    private func face(inset: CGFloat) -> some View {
        let (look, core, drag, current) = (look, core, drag, currentIndex)
        return Canvas(opaque: false, rendersAsynchronously: false) { context, size in
            MainActor.assumeIsolated {
                let palette = context.environment.nibtreePalette
                let scale = max(1, context.environment.displayScale)
                let focused = context.environment.isFocused ? current : nil
                context.withCGContext { cg in
                    look.draw(
                        core: core, focused: focused, drag: drag, inset: inset, size: size, palette: palette,
                        scale: scale, in: cg)
                }
            }
        }
        .focusable(!items.isEmpty, interactions: .edit)
        .focusEffectDisabled()
        .focused($focused)
        .onKeyPress(phases: [.down, .repeat]) { press in pressed(press) }
        .accessibilityRepresentation { spoken }
    }

    /// The rows for VoiceOver, each with its moves; the rows' own views are read after them.
    private var spoken: some View {
        VStack {
            ForEach(Array(items.enumerated()), id: \.offset) { entry in
                Text(rowLabel?(entry.element) ?? "Row \(entry.offset + 1)")
                    .accessibilityHint("Move with Option+Up or Option+Down")
                    .accessibilityAction(named: "Move up") { move(entry.offset, by: -1) }
                    .accessibilityAction(named: "Move down") { move(entry.offset, by: 1) }
            }
        }
    }
}

extension NReorderList {
    // MARK: Keyboard

    private func focus(_ index: Int) {
        guard keys.indices.contains(index) else {
            return
        }
        current = keys[index]
        focused = true
    }

    /// Moves a row one place, if there is one, and the focus with it.
    private func move(_ index: Int, by step: Int) {
        guard keys.indices.contains(index), keys.indices.contains(index + step) else {
            return
        }
        current = keys[index]
        onReorder(index, index + step)
        core.reveal(index + step)
    }

    private func pressed(_ press: KeyPress) -> KeyPress.Result {
        if press.key == .escape, drag != nil {
            stop()
            core.ignoresPress = true
            return .handled
        }
        let index = currentIndex
        guard keys.indices.contains(index), press.modifiers.isDisjoint(with: [.command, .control]) else {
            return .ignored
        }
        guard press.key == .upArrow || press.key == .downArrow else {
            return onKey?(press, index) ?? .ignored
        }
        let step = press.key == .upArrow ? -1 : 1
        if press.modifiers.contains(.option) {
            move(index, by: step)
        } else if keys.indices.contains(index + step) {
            current = keys[index + step]
            core.reveal(index + step)
        }
        return .handled
    }

    // MARK: Dragging

    /// The row a press at `spot` would drag. The grip is the row's start, up to where its own views begin.
    private func grabbed(at spot: CGPoint) -> Int? {
        dragBy == .row || spot.x < look.contentLeft ? core.row(at: spot.y) : nil
    }

    private func dragged(_ value: DragGesture.Value) {
        guard !core.ignoresPress else {
            return
        }
        if drag == nil {
            guard let from = grabbed(at: value.startLocation) else {
                core.ignoresPress = true
                return
            }
            guard abs(value.location.y - value.startLocation.y) > NReorder.dragThreshold else {
                return
            }
            // The keyboard comes along, so Escape reaches the list.
            focus(from)
            drag = NReorderDrag(from: from, to: from)
            core.point(.closedHand)
            if scrolls {
                core.startScrolling { pointer in aim(at: pointer) }
            }
        }
        aim(at: value.location.y)
    }

    /// Where the dragged row would land with the pointer at `y`; it stays when `canDrop` refuses the place.
    private func aim(at y: CGFloat) {
        guard var next = drag else {
            return
        }
        let to = NReorder.dropIndex(centers: core.places.map(\.center), position: y, from: next.from)
        next.to = (canDrop?(next.from, to) ?? true) ? to : next.from
        if next != drag {
            drag = next
        }
    }

    private func dropped() {
        core.ignoresPress = false
        let landed = drag
        stop()
        if let landed, landed.to != landed.from, keys.indices.contains(landed.from), keys.indices.contains(landed.to) {
            onReorder(landed.from, landed.to)
        }
    }

    private func stop() {
        core.stopScrolling()
        if drag != nil {
            drag = nil
            core.point(nil)
        }
    }

    /// An open hand over what can be dragged.
    private func hovered(_ phase: HoverPhase) {
        guard drag == nil else {
            return
        }
        switch phase {
        case .active(let spot): core.point(grabbed(at: spot) == nil ? nil : .openHand)
        case .ended: core.point(nil)
        }
    }
}

extension NReorderList where Heading == EmptyView, Detail == EmptyView {
    /// Rows with nothing above or under them.
    public init(
        items: [Item], itemKey: (Item) -> String, label: String, onReorder: @escaping (Int, Int) -> Void,
        rowLabel: ((Item) -> String)? = nil, canDrop: ((Int, Int) -> Bool)? = nil, dragBy: NReorderDragBy = .grip,
        maxHeight: NListBoxMaxHeight = .none, onKey: ((KeyPress, Int) -> KeyPress.Result)? = nil,
        @ViewBuilder row: @escaping (Item, Int) -> Row
    ) {
        self.init(
            items: items, itemKey: itemKey, label: label, onReorder: onReorder, rowLabel: rowLabel, canDrop: canDrop,
            dragBy: dragBy, maxHeight: maxHeight, onKey: onKey, row: row, heading: { _, _ in EmptyView() },
            detail: { _, _ in EmptyView() })
    }
}
