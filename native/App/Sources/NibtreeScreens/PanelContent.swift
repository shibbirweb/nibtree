import NibtreeKit
import NibtreeUI
import SwiftUI

/// What a side of the window shows: any panel on either side (`sidePanel` in `src/lib/views/Workspace.svelte`). A part
/// of the plan that brings a panel gives it a case here.
struct PanelContent: View {
    let panel: SidePanel
    let store: WorkspaceStore
    let changes: ChangesStore
    let files: FilesStore
    let settings: SettingsStore
    let messages: WindowMessages
    let chrome: WindowChrome
    let addFolder: @MainActor () -> Void

    var body: some View {
        switch panel {
        case .changes:
            ChangesPanel(store: store, changes: changes, settings: settings, chrome: chrome)
        case .notifications:
            NotificationsPanel(messages: messages, settings: settings)
        case .files:
            FilesPanel(
                store: store, files: files, changes: changes, settings: settings, chrome: chrome, messages: messages,
                addFolder: addFolder)
        case .branches, .scripts, .ai:
            NStack(gap: .none, grow: true) {
                NPanelHeader(title: panel.heading(workspaceName: store.workspace?.name)) {
                    HidePanelButton(panel: panel, settings: settings)
                }
                NSpacer()
            }
        }
    }
}

/// The last button in a panel's title.
struct HidePanelButton: View {
    let panel: SidePanel
    let settings: SettingsStore
    /// For VoiceOver; the tooltip without one.
    var label: String?

    var body: some View {
        let title = panel.hideTitle(settings.customKeys)
        NIconButton(icon: .x, label: label ?? title, iconSize: .normal, size: .compact, title: title) {
            settings.update { $0.hidePanel(panel) }
        }
    }
}
