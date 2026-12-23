import NibtreeUI
import SwiftUI

/// The web story's files, one folder with 2,000 in it: several can be selected, F2 renames, rows drag onto folders and
/// right clicks tell their row. Then an empty tree, which still takes drops.
struct TreeStory: View {
    private struct Entry: NTreeNode {
        let id: String
        let label: String
        var children: [Entry]?
    }

    private static let nodes = [
        Entry(
            id: "src", label: "src",
            children: [
                Entry(id: "src/lib", label: "lib", children: [Entry(id: "src/lib/cart.ts", label: "cart.ts")]),
                Entry(id: "src/main.ts", label: "main.ts"),
                Entry(id: "src/old.ts", label: "old.ts"),
            ]),
        Entry(id: "build", label: "build", children: [Entry(id: "build/app.js", label: "app.js")]),
        Entry(
            id: "gen", label: "generated (2,000 files)",
            children: (0..<2000).map { Entry(id: "gen/file-\($0).ts", label: "file-\($0).ts") }),
        Entry(id: ".DS_Store", label: ".DS_Store"),
        Entry(id: "README.md", label: "README.md"),
    ]

    private static let status: [String: NTreeDecoration] = [
        "src": NTreeDecoration(tone: .accent, badgeTitle: "Contains changes", dot: true),
        "src/lib/cart.ts": NTreeDecoration(
            tone: .accent, badge: "M", badgeTitle: "Modified", title: "src/lib/cart.ts"),
        "src/main.ts": NTreeDecoration(tone: .success, badge: "A"),
        "src/old.ts": NTreeDecoration(tone: .danger, strike: true, badge: "D"),
        "build": NTreeDecoration(ignored: true),
        ".DS_Store": NTreeDecoration(ignored: true),
    ]

    /// AppKit's character for F2.
    private static let renameKey = KeyEquivalent("\u{F705}")

    @State private var expanded = ["src", "src/lib"]
    @State private var selected: String? = "src/lib/cart.ts"
    @State private var selection = ["src/lib/cart.ts"]
    @State private var renaming: String?
    @State private var tree = NTreeControl()
    @State private var note =
        "Cmd-click and Shift-click select more. F2 renames. Drag rows onto a folder (Option copies, Escape cancels)."

    private func pressed(_ press: KeyPress) -> KeyPress.Result {
        guard press.key == Self.renameKey, let selected else {
            return .ignored
        }
        renaming = selected
        return .handled
    }

    private func dropped(_ ids: [String], _ target: Entry?, _ mode: NTreeDropMode) {
        note = "\(mode == .copy ? "Copied" : "Moved") \(ids.count) into \(target?.label ?? "the top")"
    }

    var body: some View {
        NStack(gap: .sm) {
            NTree(
                nodes: Self.nodes, label: "Files, F2 renames", expanded: $expanded, selected: $selected,
                multiple: true, selection: $selection, height: .medium, renaming: $renaming, draggable: true,
                decorate: { Self.status[$0.id] }, canDrag: { $0.id != "README.md" },
                onclick: { note = "Clicked \($0.label)" }, onkeydown: { pressed($0) },
                onbackgroundmenu: { _ in note = "Right-clicked below the rows" },
                onopen: { note = "Opened \($0.label)" },
                onrename: { node, name in note = "Renamed \(node.label) to \(name)" },
                ondrop: { ids, target, mode in dropped(ids, target, mode) },
                oncontextmenu: { node, _ in note = "Right-clicked \(node.label)" }
            )
            .control(tree)
            NTree(nodes: [Entry](), label: "Empty folder", height: .small, empty: "This folder is empty.")
            NText("\(note) Selected: \(selection.count). README.md cannot be dragged.", tone: .dim)
            NStack(direction: .row) {
                NButton("Focus the files") { tree.focus() }
            }
        }
    }
}
