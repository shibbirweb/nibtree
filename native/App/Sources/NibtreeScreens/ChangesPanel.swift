import NibtreeKit
import NibtreeUI
import SwiftUI

/// The changed files of every repository, read only (`src/lib/views/ChangesView.svelte`). Staging, the menus and the
/// commit box come with later parts.
struct ChangesPanel: View {
    let store: WorkspaceStore
    @State private var layout = ChangesLayout()
    @State private var selection: FileSelection?
    /// Where the selected row was, to select the one next to it when it goes away.
    @State private var lastIndex = 0
    @State private var list = NListRegionControl()

    var body: some View {
        NStack(gap: .none, grow: true) {
            NPanelHeader(title: "Changes", count: store.changeCount > 0 ? store.changeCount : nil) {
                NIconButton(
                    icon: .refresh, label: "Refresh all", iconSize: .medium, size: .compact, title: "Refresh All",
                    action: { refresh() })
            }
            if store.repositories.isEmpty {
                NEmptyState(
                    title: "No git repository", hint: "Scan again after adding one.", icon: .folderGit, variant: .pane,
                    iconStyle: .circle, iconTone: .accent, strong: true
                ) {
                    NButton("Scan Again", size: .small, action: { refresh() })
                }
            } else {
                files
            }
        }
    }

    private var files: some View {
        let sections = ChangeSections.sections(store.repositories, statuses: store.statuses)
        let selectable = ChangeSelection.rows(sections) { repoRoot, group in !layout.isOpen(group, in: repoRoot) }
        let selected = selection.flatMap {
            ChangeSelection.resolve($0, sections: sections, rows: selectable, lastIndex: lastIndex)
        }
        let selectedId = selected.map { ChangeRow.id(of: $0) }
        return NListRegion(
            label: "Changed files", activeId: selectedId, paddingY: .xs,
            onKeyDown: { press in move(press, from: selected, in: selectable) }
        ) {
            ForEach(ChangeRow.rows(sections, layout: layout)) { row in
                ChangesRow(
                    row: row, isNested: sections.count > 1, isSelected: row.id == selectedId,
                    activeRoot: store.activeRepository?.root,
                    toggle: { toggle(row) },
                    select: { select($0, in: selectable) },
                    activate: { activate($0) })
            }
        }
        .lazy()
        .control(list)
    }

    private func refresh() {
        Task {
            await store.refresh()
        }
    }

    private func activate(_ repoRoot: String) {
        Task {
            await store.setActiveRepository(root: repoRoot)
        }
    }

    private func toggle(_ row: ChangeRow) {
        switch row {
        case .group(let group, let repoRoot, _, _): layout.toggle(group, in: repoRoot)
        case .cleanRepositories(let count, _): layout.toggleClean(count: count)
        case .repository, .file, .nothing, .cleanRepository: break
        }
    }

    private func select(_ picked: FileSelection, in rows: [FileSelection]) {
        selection = picked
        lastIndex = rows.firstIndex(of: picked) ?? 0
    }

    /// The arrow keys move the selection and stop at both ends.
    private func move(
        _ press: KeyPress, from selected: FileSelection?, in rows: [FileSelection]
    ) -> KeyPress.Result {
        guard press.key == .downArrow || press.key == .upArrow else {
            return .ignored
        }
        if let next = ChangeSelection.moved(selected, by: press.key == .downArrow ? 1 : -1, in: rows) {
            select(next, in: rows)
            list.reveal()
        }
        return .handled
    }
}
