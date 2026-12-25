import NibtreeUI
import SwiftUI

/// Stories of the Navigation group's lists.
extension Stories {
    static let navigationLists: [Story] = [
        Story("List", group: "Navigation") { ListStory() },
        Story("ListRegion", group: "Navigation") { ListRegionStory() },
        Story("PickList", group: "Navigation") { PickListStory() },
        Story("ReorderList", group: "Navigation") { ReorderListStory() },
        Story("VirtualList", group: "Navigation") { VirtualListStory() },
        Story("Tree", group: "Navigation") { TreeStory() },
        Story("TreeRow", group: "Navigation") { TreeRowStory() },
        Story("Table", group: "Navigation") { TableStory() },
        Story("DataTable", group: "Navigation") { DataTableStory() },
    ]
}

/// The web story's lists: several selected, a tree that folds, a long virtual list that loads its pages, rows that
/// open, a list driven from a field, and a console that stays at the bottom.
private struct ListStory: View {
    var body: some View {
        NStack(gap: .md) {
            NText("listbox, multiple: Cmd or Shift click, Shift and arrows, Cmd+A", variant: .sectionLabel)
            FilesList()
            NText("tree: Left and Right fold", variant: .sectionLabel)
            BranchTree()
            NText("virtual: only the rows in view are drawn, 200 more load near the end", variant: .sectionLabel)
            CommitList()
            NText("virtual and measured: entries open to different heights (Return opens)", variant: .sectionLabel)
            CommandList()
            NText("field drive: the field keeps the focus; Up, Down and Return work the list", variant: .sectionLabel)
            DrivenList()
            NText("follow: stays at the bottom while entries arrive, until you scroll up", variant: .sectionLabel)
            ConsoleList()
        }
    }
}

private struct FilesList: View {
    private struct File {
        let path, name, folder: String
        let kind: NStatusLetter.Kind
    }

    private let files = [
        File(path: "src/lib/cart.ts", name: "cart.ts", folder: "src/lib", kind: .modified),
        File(path: "src/lib/tax.ts", name: "tax.ts", folder: "src/lib", kind: .added),
        File(path: "src/old.ts", name: "old.ts", folder: "src", kind: .deleted),
        File(path: "README.md", name: "README.md", folder: "", kind: .modified),
    ]
    @State private var selected: String? = "src/lib/cart.ts"
    @State private var selection = ["src/lib/cart.ts"]
    @State private var opened = ""

    var body: some View {
        NList(
            items: files, itemKey: { $0.path }, label: "Changed files", selected: $selected, selection: $selection,
            multiple: true, onActivate: { opened = $0.path }
        ) { file, state in
            NFileRow(
                kind: file.kind, name: file.name, directory: file.folder, selected: state.selected, variant: .list)
        }
        NText("\(selection.count) selected\(opened.isEmpty ? "" : ", opened \(opened)")", tone: .dim, size: .small)
    }
}

private struct BranchTree: View {
    private struct Branch {
        let id, label: String
        let depth: Int
    }

    @State private var open: Set<String> = ["local"]
    @State private var selected: String? = "main"

    private var branches: [Branch] {
        var rows = [Branch(id: "local", label: "Local", depth: 0)]
        if open.contains("local") {
            rows.append(Branch(id: "main", label: "main", depth: 1))
            rows.append(Branch(id: "feature/cart", label: "feature/cart", depth: 1))
        }
        rows.append(Branch(id: "remote", label: "Remote", depth: 0))
        if open.contains("remote") {
            rows.append(Branch(id: "origin/main", label: "origin/main", depth: 1))
        }
        return rows
    }

    private func fold(_ branch: Branch, _ unfolded: Bool) {
        if unfolded {
            open.insert(branch.id)
        } else {
            open.remove(branch.id)
        }
    }

    var body: some View {
        NList(
            items: branches, itemKey: { $0.id }, label: "Branches", role: .tree, selected: $selected,
            level: { $0.depth }, expanded: { $0.depth == 0 ? open.contains($0.id) : nil }, onToggle: fold
        ) { branch, state in
            NRow(
                size: .tree, selected: state.selected, depth: branch.depth,
                expanded: branch.depth > 0 ? .leaf : open.contains(branch.id) ? .open : .closed
            ) {
                if branch.depth > 0 {
                    NIcon(.branch, size: .normal)
                }
                NText(branch.label, weight: branch.depth == 0 ? .semibold : nil)
            }
        }
    }
}

private struct CommitList: View {
    @State private var selected: String? = "c0"
    @State private var loaded = 200

    var body: some View {
        NList(
            items: Array(0..<loaded), itemKey: { "c\($0)" }, label: "Commits", selected: $selected, height: .medium,
            virtual: .relaxed, onNearEnd: { loaded = min(2000, loaded + 200) }
        ) { index, state in
            NRow(size: .history, selected: state.selected) {
                NText("Commit number \(2000 - index)")
                NSpacer()
                NText("#\(index + 1)", tone: .dim, tabular: true)
            }
        }
    }
}

private struct CommandList: View {
    @State private var open: Set<Int> = [1]
    @State private var selected: String? = "1"

    private func toggle(_ index: Int) {
        if open.remove(index) == nil {
            open.insert(index)
        }
    }

    var body: some View {
        NList(
            items: Array(0..<300), itemKey: { "\($0)" }, label: "Git commands", selected: $selected, height: .medium,
            virtual: .normal, measure: true, onActivate: toggle
        ) { index, state in
            NRow(selected: state.selected, expanded: open.contains(index) ? .open : .closed) {
                NText("git status #\(index + 1)", size: .small, mono: true)
            }
            if open.contains(index) {
                NCodeBlock(
                    text: (0..<(index % 4 + 2)).map { "line \($0 + 1)" }.joined(separator: "\n"), label: "Output")
            }
        }
    }
}

private struct DrivenList: View {
    private let files = ["src/lib/cart.ts", "src/lib/tax.ts", "src/old.ts", "README.md"]
    @State private var field = NListField()
    @State private var query = ""
    @State private var selected: String?
    @State private var opened = ""

    var body: some View {
        NInput(value: $query, width: .fill, placeholder: "Type to filter", label: "Filter files")
            .nibtreeListField(field)
        NList(
            items: files.filter { query.isEmpty || $0.localizedCaseInsensitiveContains(query) }, itemKey: { $0 },
            label: "Matching files", selected: $selected, field: field, fieldKeys: .drive, onActivate: { opened = $0 }
        ) { file, state in
            NRow(selected: state.selected) { NText(file) }
        } empty: {
            NText("No files match", tone: .dim)
        }
        NText(opened.isEmpty ? "Return opens the highlighted file" : "Opened \(opened)", tone: .dim, size: .small)
    }
}

private struct ConsoleList: View {
    @State private var lines = 5

    var body: some View {
        NStack(direction: .row) {
            NButton("Run a command") { lines += 1 }
        }
        NList(
            items: Array(1...lines), itemKey: { "\($0)" }, label: "Console", role: .list, height: .small, follow: true
        ) { line, _ in
            NRow { NText("git fetch #\(line)", size: .small, mono: true) }
        }
    }
}

/// Two groups the app arranges itself; the arrow keys move over the rows of both, and the last ones scroll into view.
private struct ListRegionStory: View {
    private struct Group: Identifiable {
        let id: String
        let files: [String]
    }

    private static let groups = [
        Group(id: "Staged", files: ["src/main.ts", "README.md"]),
        Group(id: "Changes", files: ["src/app.css", "src/lib/api.ts", "package.json"]),
    ]
    private static let rows = groups.flatMap { group in group.files.map { "\(group.id):\($0)" } }

    @State private var current = "Staged:src/main.ts"
    @State private var closed: Set<String> = []
    @State private var list = NListRegionControl()

    private func open(_ group: String) -> Binding<Bool> {
        Binding(
            get: { !closed.contains(group) },
            set: { opened in
                if opened {
                    closed.remove(group)
                } else {
                    closed.insert(group)
                }
            })
    }

    private func move(_ press: KeyPress) -> KeyPress.Result {
        guard press.key == .downArrow || press.key == .upArrow else {
            return .ignored
        }
        let index = (Self.rows.firstIndex(of: current) ?? 0) + (press.key == .downArrow ? 1 : -1)
        current = Self.rows[max(0, min(Self.rows.count - 1, index))]
        list.reveal()
        return .handled
    }

    var body: some View {
        NStack(gap: .md) {
            files
            NText("lazy: 2000 rows, each made when it comes into view", variant: .sectionLabel)
            NListRegion(label: "A long list") {
                ForEach(1..<2001, id: \.self) { number in
                    NRow { NText("Row \(number)") }
                }
            }
            .lazy()
            .frame(height: NViewHeight.small.points)
        }
    }

    private var files: some View {
        NListRegion(label: "Changed files", activeId: current, paddingY: .xs, onKeyDown: { move($0) }) {
            ForEach(Self.groups) { group in
                NCollapsible(title: group.id, open: open(group.id), count: group.files.count) {
                    ForEach(group.files, id: \.self) { file in
                        let row = "\(group.id):\(file)"
                        let parts = file.split(separator: "/")
                        NFileRow(
                            kind: .modified, name: parts.last.map(String.init) ?? file,
                            directory: parts.dropLast().joined(separator: "/"), selected: row == current,
                            onSelect: { current = row }
                        )
                        .id(row)
                    }
                }
            }
        }
        .control(list)
        .frame(height: NViewHeight.small.points)
    }
}
