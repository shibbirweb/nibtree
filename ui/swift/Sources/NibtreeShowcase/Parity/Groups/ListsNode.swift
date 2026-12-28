import NibtreeTokens
import NibtreeUI
import SwiftUI

/// The list components, resolved from a scenario node.
enum ListsNode: Sendable {
    /// `values` is the `item` slot drawn for each item (its `$value` text replaced).
    case bulletList(items: [String], label: String?, emptyText: String, values: [[ResolvedNode]]?)
    case list(ListProps, empty: [ResolvedNode])
    case listBox(BoxProps, children: [ResolvedNode])
    case listRegion(RegionProps, children: [ResolvedNode])
    case pickList(PickProps)
    case reorderList(ReorderProps, [ReorderEntry])
    /// `rows` is the `row` slot drawn for each item: `$name` in its texts is its name, its `row` adds props.
    case virtualList(VirtualProps, rows: [[ResolvedNode]])
    case tree(TreeProps)
    case table(TableProps, rows: [TableRow])
    case dataTable(DataTableProps, rows: [DataTableRow], lead: [ResolvedNode], empty: [ResolvedNode])

    struct BoxProps: Sendable {
        let label: String
        let maxHeight: NListBoxMaxHeight
        let minHeight: NListBoxMinHeight
    }

    struct PickProps: Sendable {
        let items: [NPickItem]
        let label, placeholder, emptyText, query: String
    }

    struct VirtualProps: Sendable {
        let label: String
        let rowHeight: NRowHeight
        let keepInView: Int?
        let reveal: NRevealPlace
        let height: NViewHeight
    }

    struct ReorderProps: Sendable {
        let label: String
        let dragBy: NReorderDragBy
        let maxHeight: NListBoxMaxHeight
    }

    /// An item of a ReorderList: an id, and what the slots `row-<id>`, `heading-<id>` and `detail-<id>` draw for it.
    struct ReorderEntry: Sendable {
        let id: String
        let row, heading, detail: [ResolvedNode]

        init(id: String, slots: [String: [ScenarioNode]]?) {
            self.id = id
            row = ResolvedNode.list(slots?["row-\(id)"])
            heading = ResolvedNode.list(slots?["heading-\(id)"])
            detail = ResolvedNode.list(slots?["detail-\(id)"])
        }
    }

    struct RegionProps: Sendable {
        let label: String
        let role: NListRegionRole
        let busy: Bool
        let activeId: String?
        let paddingY: NSpacing
    }

    struct ListProps: Sendable {
        let items: [ListEntry]
        let label: String
        let role: NListRole
        let selected: String?
        let selection: [String]
        let multiple: Bool
        let height: NViewHeight
        let virtual: NRowHeight?
        let measure: Bool
        let field: Bool
        let fieldKeys: NListFieldKeys
        let follow, clickActivates: Bool
    }

    /// An item of a List: its row resolved at rest and selected, as the row builder draws it either way.
    struct ListEntry: Sendable {
        let id: String
        let heading: Bool
        let rest, chosen: [ResolvedNode]

        /// `template` is the `row` slot, or the `heading` slot for an item with `heading`; `$name` in its texts is the
        /// item's name, and the item's `row` adds props to it.
        init?(_ entry: PropValue, slots: [String: [ScenarioNode]]?) {
            guard let item = entry.record, let id = item["id"]?.text else {
                return nil
            }
            self.id = id
            heading = if case .bool(true)? = item["heading"] { true } else { false }
            let template = slots?[heading ? "heading" : "row"] ?? []
            let own = item["row"]?.record ?? [:]
            let drawn = { (selected: Bool) in
                ResolvedNode.list(
                    template.map { node in
                        node.replacing("$name", with: item["name"]?.text ?? "")
                            .adding(own.merging(["selected": .bool(selected)]) { _, state in state })
                    })
            }
            rest = drawn(false)
            chosen = drawn(true)
        }
    }

    init?(_ node: ScenarioNode) {
        switch node.component {
        case "BulletList":
            let items = (node.list("items") ?? []).compactMap(\.text)
            let values = node.slots?["item"].map { template in
                items.map { item in ResolvedNode.list(template.map { $0.replacing("$value", with: item) }) }
            }
            self = .bulletList(
                items: items, label: node.string("label"), emptyText: node.string("emptyText") ?? "", values: values)
        case "List":
            let props = ListProps(
                items: (node.list("items") ?? []).compactMap { ListEntry($0, slots: node.slots) },
                label: node.string("label") ?? "", role: node.string("role").flatMap(NListRole.init) ?? .listbox,
                selected: node.string("selected"), selection: (node.list("selection") ?? []).compactMap(\.text),
                multiple: node.flag("multiple"), height: node.string("height").flatMap(NViewHeight.init) ?? .auto,
                virtual: node.string("virtual").flatMap(NRowHeight.init), measure: node.flag("measure"),
                field: node.flag("field"),
                fieldKeys: node.string("fieldKeys").flatMap(NListFieldKeys.init) ?? .enter,
                follow: node.flag("follow"), clickActivates: node.flag("clickActivates"))
            self = .list(props, empty: ResolvedNode.list(node.slots?["empty"]))
        case "ListBox":
            self = .listBox(
                BoxProps(
                    label: node.string("label") ?? "",
                    maxHeight: node.string("maxHeight").flatMap(NListBoxMaxHeight.init) ?? .none,
                    minHeight: node.string("minHeight").flatMap(NListBoxMinHeight.init) ?? .none),
                children: ResolvedNode.list(node.children))
        case "ListRegion":
            self = .listRegion(
                RegionProps(
                    label: node.string("label") ?? "",
                    role: node.string("role").flatMap(NListRegionRole.init) ?? .listbox, busy: node.flag("busy"),
                    activeId: node.string("activeId"),
                    paddingY: node.string("paddingY").flatMap(NSpacing.init) ?? .none),
                children: ResolvedNode.list(node.children))
        case "PickList":
            self = .pickList(
                PickProps(
                    items: (node.list("items") ?? []).compactMap(Self.pickItem), label: node.string("label") ?? "",
                    placeholder: node.string("placeholder") ?? "Type to filter",
                    emptyText: node.string("emptyText") ?? "Nothing matches", query: node.string("query") ?? ""))
        case "ReorderList":
            self = .reorderList(
                ReorderProps(
                    label: node.string("label") ?? "",
                    dragBy: node.string("dragBy").flatMap(NReorderDragBy.init) ?? .grip,
                    maxHeight: node.string("maxHeight").flatMap(NListBoxMaxHeight.init) ?? .none),
                (node.list("items") ?? []).compactMap(\.text).map { ReorderEntry(id: $0, slots: node.slots) })
        case "VirtualList":
            let template = node.slots?["row"] ?? []
            self = .virtualList(
                VirtualProps(
                    label: node.string("label") ?? "",
                    rowHeight: node.string("rowHeight").flatMap(NRowHeight.init) ?? .normal,
                    keepInView: node.number("keepInView").map { Int($0) },
                    reveal: node.string("reveal") == "center" ? .center : .nearest,
                    height: node.string("height").flatMap(NViewHeight.init) ?? .fill),
                rows: (node.list("items") ?? []).compactMap(\.record).map { item in
                    ResolvedNode.list(
                        template.map { child in
                            child.replacing("$name", with: item["name"]?.text ?? "")
                                .adding(item["row"]?.record ?? [:])
                        })
                })
        case "Tree":
            self = .tree(
                TreeProps(
                    nodes: (node.list("nodes") ?? []).compactMap(TreeEntry.init), label: node.string("label") ?? "",
                    expanded: (node.list("expanded") ?? []).compactMap(\.text), selected: node.string("selected"),
                    multiple: node.flag("multiple"), selection: (node.list("selection") ?? []).compactMap(\.text),
                    focused: node.props?["focused"] == nil || node.flag("focused"),
                    height: node.string("height").flatMap(NViewHeight.init) ?? .fill,
                    renaming: node.string("renaming"), reveal: node.string("reveal") == "center" ? .center : .nearest,
                    draggable: node.flag("draggable"), dropRoot: node.flag("dropRoot"),
                    empty: node.string("empty") ?? "", details: TreeProps.slots("detail", of: node),
                    customIcons: TreeProps.slots("customIcon", of: node)))
        case "Table":
            self = .table(
                TableProps(
                    columns: (node.list("columns") ?? []).compactMap(TableProps.column),
                    label: node.string("label") ?? "", selected: node.string("selected"),
                    multiple: node.flag("multiple"), selection: (node.list("selection") ?? []).compactMap(\.text)),
                rows: (node.list("rows") ?? []).compactMap { TableRow($0, slots: node.slots) })
        case "DataTable":
            self = .dataTable(
                DataTableProps(
                    columns: (node.list("columns") ?? []).compactMap(TableProps.column),
                    label: node.string("label") ?? "",
                    rowHeight: node.string("rowHeight").flatMap(NRowHeight.init) ?? .relaxed,
                    height: node.string("height").flatMap(NViewHeight.init) ?? .fill,
                    selected: node.string("selected"), leadWidth: node.number("leadWidth") ?? 0,
                    field: node.flag("field"), drawsCells: DataTableProps.drawsCells(node)),
                rows: (node.list("rows") ?? []).compactMap { DataTableRow($0, slots: node.slots) },
                lead: ResolvedNode.list(node.slots?["lead"]), empty: ResolvedNode.list(node.slots?["empty"]))
        default:
            return nil
        }
    }

    private static func pickItem(_ entry: PropValue) -> NPickItem? {
        guard let item = entry.record, let value = item["value"]?.text else {
            return nil
        }
        let flag = { (name: String) -> Bool in if case .bool(true)? = item[name] { true } else { false } }
        return NPickItem(
            value: value, label: item["label"]?.text ?? "", description: item["description"]?.text,
            group: item["group"]?.text, pinned: flag("pinned"), disabled: flag("disabled"))
    }
}

extension ListsNode {
    /// The component, drawn straight into `ScenarioView`'s switch: a view of its own would cost every child a node.
    @MainActor @Erased
    var view: AnyView {
        switch self {
        case .bulletList(let items, let label, let emptyText, let values):
            if let values {
                NBulletList(items: values, label: label, emptyText: emptyText) { nodes in
                    ScenarioChildren(nodes: nodes)
                }
            } else {
                NBulletList(items: items, label: label, emptyText: emptyText)
            }
        case .list(let props, let empty):
            NList(
                items: props.items, itemKey: { $0.id }, label: props.label, role: props.role,
                selected: .constant(props.selected), selection: .constant(props.selection), multiple: props.multiple,
                skip: { $0.heading }, height: props.height, virtual: props.virtual, measure: props.measure,
                field: props.field ? NListField() : nil, fieldKeys: props.fieldKeys, follow: props.follow,
                clickActivates: props.clickActivates
            ) { entry, state in
                ScenarioChildren.content(state.selected ? entry.chosen : entry.rest)
            } empty: {
                ScenarioChildren(nodes: empty)
            }
        case .listBox(let props, let children):
            NListBox(label: props.label, maxHeight: props.maxHeight, minHeight: props.minHeight) {
                ScenarioChildren.content(children)
            }
        case .listRegion(let props, let children):
            NListRegion(
                label: props.label, role: props.role, busy: props.busy, activeId: props.activeId,
                paddingY: props.paddingY
            ) {
                Self.sections(children)
            }
        case .pickList(let props):
            NPickList(
                items: props.items, label: props.label, placeholder: props.placeholder, emptyText: props.emptyText,
                query: Binding.constant(props.query), onPick: { _ in })
        case .reorderList(let props, let entries):
            NReorderList(
                items: entries, itemKey: { $0.id }, label: props.label, onReorder: { _, _ in }, dragBy: props.dragBy,
                maxHeight: props.maxHeight
            ) { entry, _ in
                ScenarioChildren.content(entry.row)
            } heading: { entry, _ in
                ScenarioChildren.content(entry.heading)
            } detail: { entry, _ in
                ScenarioChildren.content(entry.detail)
            }
        case .virtualList(let props, let rows):
            NVirtualList(
                items: rows, rowHeight: props.rowHeight, label: props.label, keepInView: props.keepInView,
                reveal: props.reveal, height: props.height
            ) { nodes, _ in
                ScenarioChildren.content(nodes)
            }
        case .tree(let props):
            props.view
        case .table(let props, let rows):
            props.view(rows)
        case .dataTable(let props, let rows, let lead, let empty):
            props.view(rows, lead: lead, empty: empty)
        }
    }
}

extension ListsNode {
    /// What is in a region. One stack that only leaves gaps between sections is drawn as the app draws them in a lazy
    /// region: flat, each with its `roomAbove`.
    fileprivate static func sections(_ children: [ResolvedNode]) -> AnyView {
        guard children.count == 1, case .stack(let props, let sections) = children[0], props.gap == .xs else {
            return ScenarioChildren.content(children)
        }
        return AnyView(
            ForEach(sections.indices, id: \.self) { index in
                ScenarioView.content(sections[index]).roomAbove(index == 0 ? .none : props.gap)
            })
    }
}
