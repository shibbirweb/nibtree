import NibtreeUI
import SwiftUI

/// The web story's Go to File, then commands with a disabled one and a list long enough to scroll. Type to filter, move
/// with the arrows, pick with Return; Escape or a press outside closes.
struct CommandPaletteStory: View {
    private enum Shown {
        case files, commands, recent, own
    }

    private static let files = ["src/lib/cart.ts", "src/lib/tax.ts", "src/main.ts", "README.md", "package.json"]
    private static let commands = [
        NPaletteItem(id: "pull", title: "Pull", category: "Git", keys: "⇧⌘P"),
        NPaletteItem(id: "push", title: "Push", category: "Git", disabled: true, reason: "No repository"),
        NPaletteItem(id: "wrap", title: "Word Wrap", category: "View", checked: true),
    ]

    @State private var shown: Shown?
    @State private var query = ""
    @State private var picked = "nothing yet"
    @State private var recent = (1...40).map { "src/lib/file\($0).ts" }
    @State private var control = NCommandPaletteControl()
    @State private var field = NListField()
    @State private var selected: String?

    private func isOpen(_ palette: Shown) -> Binding<Bool> {
        Binding(get: { shown == palette }, set: { shown = $0 ? palette : nil })
    }

    private func open(_ palette: Shown) {
        query = ""
        shown = palette
    }

    private func pick(_ item: NPaletteItem) {
        picked = item.id
        shown = nil
    }

    private func items(_ paths: [String], section: String?) -> [NPaletteItem] {
        paths.filter { query.isEmpty || $0.localizedCaseInsensitiveContains(query) }.map { path in
            let slash = path.lastIndex(of: "/")
            let name = slash.map { String(path[path.index(after: $0)...]) } ?? path
            let found = name.range(of: query, options: .caseInsensitive)
            let ranges = found.map { match in
                let start = match.lowerBound.utf16Offset(in: name)
                return [start..<match.upperBound.utf16Offset(in: name)]
            }
            return NPaletteItem(
                id: path, title: name, ranges: ranges ?? [], icon: .file,
                folder: slash.map { String(path[..<$0]) }, section: section)
        }
    }

    var body: some View {
        NStack(padding: .lg, align: .start) {
            NButton("Go to File...") { open(.files) }
            NButton("Commands") { open(.commands) }
            NButton("Recent Files (long)") { open(.recent) }
            NButton("Own list, text selected") {
                open(.own)
                query = "ts"
            }
            NText("Picked: \(picked)", tone: .dim)
        }
        .frame(width: 760, height: 560, alignment: .topLeading)
        .overlay { palettes }
    }

    @ViewBuilder
    private var palettes: some View {
        let files = items(Self.files, section: "Files")
        NCommandPalette(
            open: isOpen(.files), items: files, query: $query, placeholder: "File name",
            status: "\(files.count) files", label: "Go to File", onpick: { pick($0) },
            head: { NText("Go to File", weight: .semibold) },
            footer: { NText("Return opens, Esc closes", tone: .faint, size: .small) })
        NCommandPalette(
            open: isOpen(.commands),
            items: Self.commands.filter { query.isEmpty || $0.title.localizedCaseInsensitiveContains(query) },
            query: $query, fieldIcon: .carets, label: "Commands", onpick: { pick($0) })
        NCommandPalette(
            open: isOpen(.recent), items: items(recent, section: nil), query: $query,
            placeholder: "Type to filter", fieldSize: .compact, label: "Recent Files", preferred: "src/lib/file2.ts",
            onpick: { pick($0) },
            rowEnd: { item in
                NIconButton(icon: .x, label: "Remove \(item.title)", iconSize: .compact, size: .micro) {
                    recent.removeAll { $0 == item.id }
                }
            },
            head: {
                NText("Recent Files", weight: .semibold)
                NButton("Next", size: .small) { control.step(by: 1) }
            }
        )
        .control(control)
        NCommandPalette(
            open: isOpen(.own), query: $query, size: .wide, label: "Search", field: field,
            results: {
                NList(
                    items: files, itemKey: \.id, label: "Results", selected: $selected, field: field,
                    fieldKeys: .drive, clickActivates: true, onActivate: { pick($0) }
                ) { item, state in
                    NRow(selected: state.selected) {
                        NHighlightText(text: item.title, ranges: item.ranges).line()
                        NHighlightText(text: item.folder ?? "", ranges: [])
                            .line(tone: .faint, size: .small, givesWay: true)
                    }
                    .nibtreeHelp(item.id)
                }
            }
        )
        .selectingQuery()
    }
}
