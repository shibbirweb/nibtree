import NibtreeTokens
import NibtreeUI
import SwiftUI

extension RowsNode {
    /// A TreeRow scenario's props, read in `RowsNode`'s init (kept here, as that file is near the line limit).
    struct TreeRowProps: Sendable {
        /// The row's node: the web's `{ id, label }`; whether it is a folder is on the row.
        struct Node: NTreeNode, Sendable {
            let id: String
            let label: String
            let children: [Node]?
        }

        let row: NTreeRowData<Node>
        let icon: GMIconName?
        let selected, focused: Bool
        let decoration: NTreeDecoration?
        let renaming, dropTarget: Bool
        let detail, customIcon: [ResolvedNode]?

        @MainActor @ViewBuilder
        var view: some View {
            if let detail, let customIcon {
                NTreeRow(
                    row: row, icon: icon, selected: selected, focused: focused, decoration: decoration,
                    renaming: renaming, dropTarget: dropTarget, detail: { _ in ScenarioChildren(nodes: detail) },
                    customIcon: { _, _ in ScenarioChildren(nodes: customIcon) })
            } else if let detail {
                NTreeRow(
                    row: row, icon: icon, selected: selected, focused: focused, decoration: decoration,
                    renaming: renaming, dropTarget: dropTarget, detail: { _ in ScenarioChildren(nodes: detail) })
            } else if let customIcon {
                NTreeRow(
                    row: row, icon: icon, selected: selected, focused: focused, decoration: decoration,
                    renaming: renaming, dropTarget: dropTarget,
                    customIcon: { _, _ in ScenarioChildren(nodes: customIcon) })
            } else {
                NTreeRow(
                    row: row, icon: icon, selected: selected, focused: focused, decoration: decoration,
                    renaming: renaming, dropTarget: dropTarget)
            }
        }
    }

    private static func isOn(_ name: String, in record: [String: PropValue]) -> Bool {
        if case .bool(true)? = record[name] {
            return true
        }
        return false
    }

    /// A scenario's row: logic/treeModel.ts's `TreeRow` in JSON.
    static func treeData(_ row: [String: PropValue]) -> NTreeRowData<TreeRowProps.Node> {
        let node = row["node"]?.record ?? [:]
        let folder = isOn("isFolder", in: row)
        return NTreeRowData(
            node: TreeRowProps.Node(
                id: node["id"]?.text ?? "", label: node["label"]?.text ?? "", children: folder ? [] : nil),
            depth: Int(row["depth"]?.numberValue ?? 0), parent: row["parent"]?.text, isFolder: folder,
            expanded: isOn("expanded", in: row))
    }

    /// A scenario's decoration: logic/treeModel.ts's `TreeDecoration` in JSON.
    static func treeDecoration(_ given: [String: PropValue]) -> NTreeDecoration {
        NTreeDecoration(
            tone: given["tone"]?.text.flatMap(NText.Tone.init), strike: isOn("strike", in: given),
            badge: given["badge"]?.text, cut: isOn("cut", in: given), ignored: isOn("ignored", in: given),
            root: isOn("root", in: given), repo: isOn("repo", in: given), tag: given["tag"]?.text,
            badgeTitle: given["badgeTitle"]?.text, dot: isOn("dot", in: given), title: given["title"]?.text,
            open: isOn("open", in: given))
    }
}
