import NibtreeKit
import NibtreeUI
import SwiftUI

/// The changed files of every repository, read only (`src/lib/views/ChangesView.svelte`). Staging, the menus and the
/// commit box come with later parts.
struct ChangesPanel: View {
    let store: WorkspaceStore
    let changes: ChangesStore
    let settings: SettingsStore
    @State private var region = NListRegionControl()

    var body: some View {
        NStack(gap: .none, grow: true) {
            NStack(responsive: true) {
                NPanelHeader(title: "Changes", count: store.changeCount > 0 ? store.changeCount : nil) {
                    NIconButton(
                        icon: .refresh, label: "Refresh all", iconSize: .medium, size: .compact, title: "Refresh All",
                        action: { refresh() })
                    HidePanelButton(panel: .changes, settings: settings, label: "Hide changes")
                }
            }
            if store.repositories.isEmpty {
                NEmptyState(
                    title: "No git repository", hint: "Initialize one here, or scan again after adding one.",
                    icon: .folderGit, variant: .pane, iconStyle: .circle, iconTone: .accent, strong: true
                ) {
                    NStack(direction: .row, gap: .md, justify: .center, wrap: true) {
                        NButton(
                            "Initialize Repository", variant: .primary, size: .small, disabled: store.busy != nil,
                            action: { initialize() })
                        NButton(
                            "Scan Again", size: .small, disabled: store.busy != nil, action: { refresh() })
                    }
                }
            } else {
                files
            }
        }
    }

    private var files: some View {
        let list = changes.list(of: store)
        return NListRegion(
            label: "Changed files", activeId: list.selectedId, paddingY: .xs,
            onKeyDown: { press in move(press, in: list) }
        ) {
            ForEach(list.rows) { row in
                ChangesRow(
                    row: row, isNested: list.isNested, isSelected: row.id == list.selectedId,
                    activeRoot: store.activeRepository?.root,
                    toggle: { changes.toggle(row) },
                    select: { changes.select($0, in: list) },
                    activate: { activate($0) })
            }
        }
        .lazy()
        .control(region)
    }

    private func refresh() {
        Task {
            await store.refresh()
        }
    }

    /// In the first folder, as the current app.
    private func initialize() {
        guard let folder = store.folders.first else {
            return
        }
        Task {
            await store.initializeRepository(in: folder.root)
        }
    }

    private func activate(_ repoRoot: String) {
        Task {
            await store.setActiveRepository(root: repoRoot)
        }
    }

    /// The arrow keys move the selection and stop at both ends.
    private func move(_ press: KeyPress, in list: ChangesList) -> KeyPress.Result {
        guard press.key == .downArrow || press.key == .upArrow else {
            return .ignored
        }
        if changes.moveSelection(by: press.key == .downArrow ? 1 : -1, in: list) {
            region.reveal()
        }
        return .handled
    }
}
