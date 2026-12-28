import NibtreeKit
import NibtreeUI
import SwiftUI

/// The changed files of every repository (`src/lib/views/ChangesView.svelte`). The commit box comes with part 29.
struct ChangesPanel: View {
    let store: WorkspaceStore
    let changes: ChangesStore
    let settings: SettingsStore
    let chrome: WindowChrome
    @State private var region = NListRegionControl()

    var body: some View {
        NStack(gap: .none, grow: true) {
            NStack(responsive: true) {
                NPanelHeader(title: "Changes", count: store.changeCount > 0 ? store.changeCount : nil) {
                    // One repository has its buttons here.
                    if store.repositories.count == 1, store.statuses[store.repositories[0].root] != nil {
                        RefreshRepositoryButton(repo: store.repositories[0], changes: changes, size: .row)
                    } else {
                        NIconButton(
                            icon: .refresh, label: "Refresh all", iconSize: .medium, size: .compact,
                            title: "Refresh All", action: { refresh() })
                    }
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
            onKeyDown: { press in pressed(press) }
        ) {
            ForEach(list.rows) { row in
                ChangesRow(
                    row: row, isNested: list.isNested, isSelected: row.id == list.selectedId,
                    activeRoot: store.activeRepository?.root, isBusy: store.busy != nil, changes: changes,
                    select: { changes.pick($0, in: list) },
                    openMenu: { items, spot in chrome.openContextMenu(items, at: spot) }
                )
                .roomAbove(NSpacing(list.rooms[row.id]))
            }
        }
        .lazy()
        .control(region)
        .onChange(of: changes.reveals) { region.reveal() }
        .onAppear {
            // Once the list is there: a row may have been selected while it was hidden.
            Task { region.reveal() }
        }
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

    private func pressed(_ press: KeyPress) -> KeyPress.Result {
        guard let key = ChangesKey(press) else {
            return .ignored
        }
        return changes.press(key, isRepeat: press.phase == .repeat) ? .handled : .ignored
    }
}

extension NSpacing {
    /// The gaps of the web's stacks between the parts of the list.
    init(_ room: ChangeRoom?) {
        self =
            switch room {
            case nil: .none
            case .group: .xs
            case .repository: .xxs
            case .cleanRepositories: .sm
            }
    }
}

extension ChangesKey {
    /// Keys with Command, Control or Option are for others, such as Cmd+Return for a commit.
    init?(_ press: KeyPress) {
        guard press.modifiers.isDisjoint(with: [.command, .control, .option]) else {
            return nil
        }
        switch press.key {
        case .upArrow: self = .up
        case .downArrow: self = .down
        // Return, Enter on the number pad, and Space.
        case .return, KeyEquivalent("\u{3}"), .space: self = .activate
        // Backspace comes as either, whatever SwiftUI calls it.
        case .delete, KeyEquivalent("\u{7F}"), .deleteForward: self = .discard
        default: return nil
        }
    }
}
