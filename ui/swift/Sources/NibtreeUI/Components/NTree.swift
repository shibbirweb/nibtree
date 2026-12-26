import AppKit
import NibtreeTokens
import SwiftUI

/// A file-tree style list: folders open and close, rows indent by depth, and only rows in view are drawn: the Swift
/// side of ui/web `Tree` (docs/components/Tree.md). A click selects (Cmd and Shift add with `multiple`), a double
/// click or Return opens a file, the arrow keys move like the Files panel. Rows can carry a decoration, be renamed in
/// place, and be dragged onto folders: Option copies, a hovered closed folder opens, the list scrolls near its edges,
/// Escape cancels. `customIcon` draws a row's icon instead of `iconFor`, `detail` dim content at its end.
///
/// Where the web passes DOM events: `onclick` reads `NSEvent.modifierFlags`; `onkeydown` returns `.handled` to keep a
/// key from the tree; `oncontextmenu` and `onbackgroundmenu` get the spot in the window, from its top left. `ondrop`
/// gets nil for the top level. `focus()` and the drag from outside are on `NTreeControl` (`control(_:)`).
///
/// The keyboard and the rows' strong color work as in an `NListRegion` with the tree role. An AppKit view hears right
/// clicks, there only for a tree with a menu or a control. The tree fills its parent, or has its list's set `height`.
public struct NTree<Node: NTreeNode, CustomIcon: View, Detail: View>: View {
    private let nodes: [Node]
    private let label: String
    @Binding private var expanded: [String]
    @Binding var selected: String?
    let multiple: Bool
    @Binding var selection: [String]
    private let focused: Bool
    private let height: NViewHeight
    @Binding var renaming: String?
    private let reveal: NRevealPlace
    private let draggable: Bool
    private let dropRoot: Bool
    private let empty: String
    private let iconFor: (Node, Bool) -> GMIconName?
    private let decorate: (Node) -> NTreeDecoration?
    private let canDrag: (Node) -> Bool
    private let onclick: ((Node) -> Void)?
    let onkeydown: ((KeyPress) -> KeyPress.Result)?
    private let onbackgroundmenu: ((CGPoint) -> Void)?
    let onopen: ((Node) -> Void)?
    private let onrename: ((Node, String) -> Void)?
    private let ondrop: (([String], Node?, NTreeDropMode) -> Void)?
    private let oncontextmenu: ((Node, CGPoint) -> Void)?
    private let detail: (Node) -> Detail
    private let customIcon: (Node, Bool) -> CustomIcon
    private var controller: NTreeControl?
    /// What it keeps, in one state: SwiftUI pays for each one.
    private struct Kept {
        let region: NListRegionCore
        let over: NListCore
        let dragger: NTreeDragger
        var drag: NTreeDrag?
        /// The rows did not fit once: they are in a list of their own from then on, which scrolls them.
        var scrolls: Bool = false
        /// The last row clicked without Shift, where a range starts.
        var anchor: String?
    }

    @State private var kept = Kept(region: NListRegionCore(), over: NListCore(), dragger: NTreeDragger())
    private var region: NListRegionCore { kept.region }
    private var over: NListCore { kept.over }
    var dragger: NTreeDragger { kept.dragger }
    private var drag: NTreeDrag? { get { kept.drag } nonmutating set { kept.drag = newValue } }
    private var scrolls: Bool { get { kept.scrolls } nonmutating set { kept.scrolls = newValue } }
    private var anchor: String? { get { kept.anchor } nonmutating set { kept.anchor = newValue } }
    @FocusState private var hasKeyboard: Bool

    public init(
        nodes: [Node], label: String, expanded: Binding<[String]> = .constant([]),
        selected: Binding<String?> = .constant(nil), multiple: Bool = false,
        selection: Binding<[String]> = .constant([]), focused: Bool = true, height: NViewHeight = .fill,
        renaming: Binding<String?> = .constant(nil), reveal: NRevealPlace = .nearest, draggable: Bool = false,
        dropRoot: Bool = false, empty: String = "",
        iconFor: @escaping (Node, Bool) -> GMIconName? = { node, _ in node.children == nil ? .file : .folder },
        decorate: @escaping (Node) -> NTreeDecoration? = { _ in nil },
        canDrag: @escaping (Node) -> Bool = { _ in true }, onclick: ((Node) -> Void)? = nil,
        onkeydown: ((KeyPress) -> KeyPress.Result)? = nil,
        onbackgroundmenu: ((CGPoint) -> Void)? = nil, onopen: ((Node) -> Void)? = nil,
        onrename: ((Node, String) -> Void)? = nil, ondrop: (([String], Node?, NTreeDropMode) -> Void)? = nil,
        oncontextmenu: ((Node, CGPoint) -> Void)? = nil, @ViewBuilder detail: @escaping (Node) -> Detail,
        @ViewBuilder customIcon: @escaping (Node, Bool) -> CustomIcon
    ) {
        self.nodes = nodes
        self.label = label
        _expanded = expanded
        _selected = selected
        self.multiple = multiple
        _selection = selection
        self.focused = focused
        self.height = height
        _renaming = renaming
        self.reveal = reveal
        self.draggable = draggable
        self.dropRoot = dropRoot
        self.empty = empty
        self.iconFor = iconFor
        self.decorate = decorate
        self.canDrag = canDrag
        self.onclick = onclick
        self.onkeydown = onkeydown
        self.onbackgroundmenu = onbackgroundmenu
        self.onopen = onopen
        self.onrename = onrename
        self.ondrop = ondrop
        self.oncontextmenu = oncontextmenu
        self.detail = detail
        self.customIcon = customIcon
    }

    /// The tree with its `focus()` and the drag from outside in `control`.
    public func control(_ control: NTreeControl) -> Self {
        var tree = self
        tree.controller = control
        return tree
    }

    typealias Rows = [NTreeRowData<Node>]

    public var body: some View {
        let rows = NTreeModel.rows(nodes, expanded: Set(expanded))
        let current = selected.flatMap { id in rows.firstIndex { $0.node.id == id } }
        wire(rows)
        return surface(rows, current: current)
            .environment(\.nibtreeRegion, region)
            .environment(\.nibtreeRegionFocused, hasKeyboard ? .tree : nil)
            .focusable(interactions: .edit)
            .focusEffectDisabled()
            .focused($hasKeyboard)
            .onKeyPress(phases: [.down, .repeat]) { press in pressed(press, rows, current: current) }
            .onDisappear { dragger.cancel() }
            // The ghost may leave a tree in a window without a host: it goes over what comes after it in its stack.
            .zIndex(drag == nil ? 0 : 1)
            .layoutValue(key: NStackGrows.self, value: true)
            .layoutValue(key: NStackShrinks.self, value: true)
            .accessibilityElement(children: .contain)
            .accessibilityLabel(label)
    }

    /// The rows with what the pointer does on them: the drop outline, the drag and its ghost, and right clicks.
    private func surface(_ rows: Rows, current: Int?) -> some View {
        let look = NVirtualListLook(count: rows.count, rowHeight: NRowHeight.normal.points, height: height.points)
        let whole = !scrolls && !look.startsScrolling
        return NTreeFrame(
            look: look, placed: dragger.placed, overflow: whole ? NOptionListOverflow(scrolls: $kept.scrolls) : nil
        ) {
            if rows.isEmpty, !empty.isEmpty {
                NEmptyState(title: empty, variant: .panel, titleTone: .dim)
                    .layoutValue(key: NTreePart.self, value: .message)
            }
            content(rows, current: current, whole: whole)
            // One choice for what a tree rarely has.
            if dropRoot || drag != nil || hearsRightClicks {
                covers(rows)
            }
        }
        .contentShape(Rectangle())
        .onTapGesture { region.takeFocus?() }
        .gesture(dragging, including: draggable && renaming == nil ? .all : .subviews)
    }

    private var hearsRightClicks: Bool { controller != nil || oncontextmenu != nil || onbackgroundmenu != nil }

    /// What lies on all of the tree: the drop outline behind the rows, and over them what hears right clicks and the
    /// drag's ghost.
    @ViewBuilder
    private func covers(_ rows: Rows) -> some View {
        if dropRoot || drag?.target == .top {
            NTreeDropRoot().zIndex(-1).layoutValue(key: NTreePart.self, value: .cover)
        }
        if hearsRightClicks {
            NListHost(core: over, onMenu: { spot, inWindow in rightClick(rows, at: spot, inWindow: inWindow) })
                .layoutValue(key: NTreePart.self, value: .cover)
        }
        if let drag, !drag.outside {
            let labels = drag.ids.map { name($0) }
            NTreeGhostMark(text: NTreeDrop.text(labels, mode: drag.mode), pointer: dragger.pointer)
                .layoutValue(key: NTreePart.self, value: .cover)
        }
    }

    /// The rows, each in the tree's own layout while they fit (`whole`), or in a list that draws those in view.
    @ViewBuilder
    private func content(_ rows: Rows, current: Int?, whole: Bool) -> some View {
        let picked: Set<String> = multiple ? Set(selection) : []
        let folder: String? = if case .folder(let id)? = drag?.target { id } else { nil }
        let parents: [String: String] = folder == nil ? [:] : dragger.parents
        let view = { (row: NTreeRowData<Node>) in
            let id = row.node.id
            let icon = CustomIcon.self == EmptyView.self ? iconFor(row.node, row.expanded) : nil
            let chosen = multiple ? picked.contains(id) : id == selected
            let tinted = folder.map { NTreeDrop.isInside(id, folder: $0, parents: parents) } ?? false
            return NTreeRow(
                row: row, icon: icon, selected: chosen, focused: focused && id == selected,
                decoration: decorate(row.node), renaming: renaming == id, dropTarget: tinted,
                onclick: { click(row.node, in: rows) }, ondblclick: { activate(row) },
                onrename: { name in rename(row.node, to: name) }, detail: detail, customIcon: customIcon)
        }
        if whole {
            ForEach(rows.indices, id: \.self) { index in
                view(rows[index]).layoutValue(key: NListIndex.self, value: index)
            }
        } else {
            NVirtualList(items: rows, label: label, keepInView: current, reveal: reveal, height: height) { row, _ in
                view(row)
            }
            .control(dragger.list)
            .layoutValue(key: NTreePart.self, value: .list)
        }
    }

    /// Hands this body's rows and actions to what outlives it: the drag, the keyboard focus and the control.
    private func wire(_ rows: Rows) {
        let (focus, shown) = ($hasKeyboard, $kept.drag)
        region.takeFocus = { focus.wrappedValue = true }
        controller?.region = region
        controller?.dragger = dragger
        controller?.over = over
        let row = { (id: String) in rows.first { $0.node.id == id } }
        dragger.host = NTreeDragHost(
            rowCount: rows.count, rowId: { rows.indices.contains($0) ? rows[$0].node.id : nil },
            canDrag: { rows.indices.contains($0) && canDrag(rows[$0].node) },
            idsFor: { multiple && selection.contains($0) ? selection : [$0] },
            isFolder: { row($0)?.isFolder ?? false },
            isClosedFolder: { id in row(id).map { $0.isFolder && !$0.expanded } ?? false },
            parents: { NTreeDrop.parents(nodes) }, open: { setOpen($0, true) },
            drop: { ids, place, mode in
                let target: Node? = if case .folder(let id) = place { NTreeModel.find(id, in: nodes) } else { nil }
                ondrop?(ids, target, mode)
            },
            show: { shown.wrappedValue = $0 })
    }
}

extension NTree {
    private func name(_ id: String) -> String { NTreeModel.find(id, in: nodes)?.label ?? id }

    func setOpen(_ id: String, _ open: Bool) {
        let others = expanded.filter { $0 != id }
        expanded = open ? others + [id] : others
    }

    // MARK: Pointer

    private var dragging: some Gesture {
        DragGesture(minimumDistance: NReorder.dragThreshold, coordinateSpace: .local)
            .onChanged { value in
                if !hasKeyboard {
                    // A press gives the tree the keyboard, so Escape reaches the drag.
                    region.takeFocus?()
                }
                dragger.moved(from: value.startLocation, to: value.location, modifiers: NSEvent.modifierFlags)
            }
            .onEnded { _ in dragger.released() }
    }

    private func pick(_ id: String, in rows: Rows, modifiers: NSEvent.ModifierFlags) {
        selected = id
        guard multiple else {
            return
        }
        let next = NRowPick(ids: selection, anchor: anchor).picking(
            id, order: rows.map(\.node.id), toggle: modifiers.contains(.command) || modifiers.contains(.control),
            range: modifiers.contains(.shift))
        selection = next.ids
        anchor = next.anchor
    }

    private func click(_ node: Node, in rows: Rows) {
        pick(node.id, in: rows, modifiers: NSEvent.modifierFlags)
        onclick?(node)
    }

    /// A right click on a row selects it first, unless it is selected; anywhere else it is the background's.
    private func rightClick(_ rows: Rows, at spot: CGPoint, inWindow: CGPoint) {
        region.takeFocus?()
        guard let index = dragger.row(at: spot), rows.indices.contains(index) else {
            onbackgroundmenu?(inWindow)
            return
        }
        let node = rows[index].node
        if !(multiple ? selection.contains(node.id) : node.id == selected) {
            pick(node.id, in: rows, modifiers: [])
        }
        oncontextmenu?(node, inWindow)
    }

    private func activate(_ row: NTreeRowData<Node>) {
        if row.isFolder {
            // As it is now: the click before may have opened or closed it, and this body's row does not know yet.
            setOpen(row.node.id, !expanded.contains(row.node.id))
        } else {
            onopen?(row.node)
        }
    }

    private func rename(_ node: Node, to name: String?) {
        renaming = nil
        if let name, !name.isEmpty, name != node.label {
            onrename?(node, name)
        }
    }
}
