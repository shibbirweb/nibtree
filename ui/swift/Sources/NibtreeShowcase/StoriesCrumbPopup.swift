import NibtreeUI
import SwiftUI

/// The web story's list, then one that opens under its crumb: long enough to scroll, with a note at its end. Type to
/// filter it, press outside it or Escape to close it.
struct CrumbPopupStory: View {
    private static let entries = [
        NCrumbEntry(id: "components", name: "components", icon: .folder, folder: true),
        NCrumbEntry(id: "cart.ts", name: "cart.ts", icon: .file, tone: .modified),
        NCrumbEntry(id: "tax.ts", name: "tax.ts", icon: .file, tone: .added),
        NCrumbEntry(id: "old.ts", name: "old.ts", icon: .file, tone: .conflict),
    ]
    private static let files = (1...60).map { index in
        NCrumbEntry(
            id: "file\(index)", name: "file\(index).ts", fileIcon: nil, tone: index % 7 == 0 ? .modified : nil,
            title: "src/lib/file\(index).ts")
    }
    private nonisolated static let space = "crumbs"

    @State private var query = ""
    @State private var selected = 0
    @State private var picked = "nothing yet"
    @State private var open = false
    @State private var fileQuery = ""
    @State private var fileSelected = 20
    @State private var crumb = CGRect.zero

    private func matching(_ entries: [NCrumbEntry], _ query: String) -> [NCrumbEntry] {
        query.isEmpty ? entries : entries.filter { $0.name.localizedCaseInsensitiveContains(query) }
    }

    var body: some View {
        let shown = matching(Self.entries, query)
        NStack(gap: .lg, padding: .lg) {
            NCrumbPopup(
                entries: shown, query: $query, selected: $selected, message: "No matches", label: "src/lib",
                onpick: { picked = $0.name })
            NText("Picked: \(picked)", tone: .dim)
            NStack(direction: .row) {
                NButton("lib", icon: .folder) { open.toggle() }
                    .onGeometryChange(for: CGRect.self) { $0.frame(in: .named(Self.space)) } action: { crumb = $0 }
            }
        }
        .frame(width: 520, height: 620, alignment: .topLeading)
        .overlay {
            if open {
                files
            }
        }
        .coordinateSpace(.named(Self.space))
        .onChange(of: query) { selected = 0 }
        .onChange(of: fileQuery) { fileSelected = 0 }
    }

    private var files: some View {
        let shown = matching(Self.files, fileQuery)
        return NCrumbPopup(
            entries: shown, query: $fileQuery, selected: $fileSelected, message: "No matches",
            note: shown.isEmpty ? "" : "Only the first 60 show", label: "src/lib files", anchor: crumb,
            onpick: { entry in
                picked = entry.name
                open = false
            },
            onclose: { open = false })
    }
}
