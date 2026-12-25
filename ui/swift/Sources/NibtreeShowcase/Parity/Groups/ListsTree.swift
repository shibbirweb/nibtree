import NibtreeTokens
import NibtreeUI
import SwiftUI

extension ListsNode {
    /// A node of a Tree scenario: the web's `{ id, label, children? }` with its `icon` and `decoration` beside them,
    /// which stand for `iconFor` and `decorate`.
    struct TreeEntry: NTreeNode, Sendable {
        let id: String
        let label: String
        let children: [TreeEntry]?
        let icon: GMIconName?
        let decoration: NTreeDecoration?

        init?(_ entry: PropValue) {
            guard let node = entry.record, let id = node["id"]?.text else {
                return nil
            }
            self.id = id
            label = node["label"]?.text ?? ""
            if case .list(let inside)? = node["children"] {
                children = inside.compactMap(TreeEntry.init)
            } else {
                children = nil
            }
            icon = node["icon"]?.text.flatMap(GMIconName.init)
            decoration = node["decoration"]?.record.map(RowsNode.treeDecoration)
        }
    }

    struct TreeProps: Sendable {
        let nodes: [TreeEntry]
        let label: String
        let expanded: [String]
        let selected: String?
        let multiple: Bool
        let selection: [String]
        let focused: Bool
        let height: NViewHeight
        let renaming: String?
        let reveal: NRevealPlace
        let draggable, dropRoot: Bool
        let empty: String
        /// What a row's `detail` and `customIcon` draw, by the row's id; nil when the scenario has none.
        let details, customIcons: [String: [ResolvedNode]]?

        /// The slots named `<name>-<id>`, by their id; nil when there are none.
        static func slots(_ name: String, of node: ScenarioNode) -> [String: [ResolvedNode]]? {
            var found: [String: [ResolvedNode]] = [:]
            for (slot, nodes) in node.slots ?? [:] where slot.hasPrefix("\(name)-") {
                found[String(slot.dropFirst(name.count + 1))] = ResolvedNode.list(nodes)
            }
            return found.isEmpty ? nil : found
        }

        private static func icon(_ entry: TreeEntry) -> GMIconName? {
            entry.icon ?? (entry.children == nil ? .file : .folder)
        }

        @MainActor @ViewBuilder
        var view: some View {
            if let details, let customIcons {
                NTree(
                    nodes: nodes, label: label, expanded: .constant(expanded), selected: .constant(selected),
                    multiple: multiple, selection: .constant(selection), focused: focused, height: height,
                    renaming: .constant(renaming), reveal: reveal, draggable: draggable, dropRoot: dropRoot,
                    empty: empty, decorate: { $0.decoration },
                    detail: { ScenarioChildren(nodes: details[$0.id] ?? []) },
                    customIcon: { entry, _ in ScenarioChildren(nodes: customIcons[entry.id] ?? []) })
            } else {
                NTree(
                    nodes: nodes, label: label, expanded: .constant(expanded), selected: .constant(selected),
                    multiple: multiple, selection: .constant(selection), focused: focused, height: height,
                    renaming: .constant(renaming), reveal: reveal, draggable: draggable, dropRoot: dropRoot,
                    empty: empty, iconFor: { entry, _ in Self.icon(entry) }, decorate: { $0.decoration })
            }
        }
    }
}
