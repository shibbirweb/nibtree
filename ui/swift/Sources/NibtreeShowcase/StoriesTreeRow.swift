import NibtreeUI
import SwiftUI

/// Rows of a small project without a Tree around them: a click selects, a double click folds a folder or renames a
/// file, and each row shows one of the decorations. (The web page only points to Tree.)
struct TreeRowStory: View {
    private struct Entry: NTreeNode {
        let id: String
        let label: String
        var children: [Entry]?
    }

    private static let nodes = [
        Entry(
            id: "nibtree", label: "nibtree",
            children: [
                Entry(
                    id: "src", label: "src",
                    children: [
                        Entry(id: "main", label: "main.ts"), Entry(id: "old", label: "old.ts"),
                        Entry(id: "logo", label: "logo.psd"),
                    ]),
                Entry(id: "vendor", label: "vendor", children: []),
                Entry(id: "modules", label: "node_modules", children: []),
                Entry(id: "readme", label: "README.md"),
            ]),
    ]

    private static let decorations: [String: NTreeDecoration] = [
        "nibtree": NTreeDecoration(root: true),
        "src": NTreeDecoration(tone: .warning, badgeTitle: "Holds changes", dot: true),
        "main": NTreeDecoration(tone: .warning, badge: "M", badgeTitle: "Modified, not staged"),
        "old": NTreeDecoration(tone: .danger, strike: true, badge: "D", badgeTitle: "Deleted"),
        "logo": NTreeDecoration(tag: "LFS"),
        "vendor": NTreeDecoration(repo: true, title: "A repository in this folder"),
        "modules": NTreeDecoration(ignored: true),
    ]

    @State private var expanded: Set<String> = ["nibtree", "src"]
    @State private var selected = "main"
    @State private var renaming: String?
    @State private var names: [String: String] = [:]

    private var rows: [NTreeRowData<Entry>] {
        NTreeModel.rows(Self.nodes, expanded: expanded).map { row in
            let entry = Entry(
                id: row.node.id, label: names[row.node.id] ?? row.node.label, children: row.node.children)
            return NTreeRowData(
                node: entry, depth: row.depth, parent: row.parent, isFolder: row.isFolder, expanded: row.expanded)
        }
    }

    var body: some View {
        NListRegion(label: "Project", role: .tree) {
            ForEach(rows, id: \.node.id) { row in
                let id = row.node.id
                NTreeRow(
                    row: row, icon: row.isFolder ? .folder : .file, selected: selected == id, focused: selected == id,
                    decoration: Self.decorations[id], renaming: renaming == id, onclick: { selected = id },
                    ondblclick: { activate(row) },
                    onrename: { name in
                        renaming = nil
                        names[id] = name ?? names[id]
                    },
                    detail: { node in
                        if node.id == "readme" {
                            NText("2 KB", tone: .faint, size: .small)
                        }
                    })
            }
        }
        .frame(width: 280, height: 220)
    }

    private func activate(_ row: NTreeRowData<Entry>) {
        if row.expanded {
            expanded.remove(row.node.id)
        } else if row.isFolder {
            expanded.insert(row.node.id)
        } else {
            renaming = row.node.id
        }
    }
}
