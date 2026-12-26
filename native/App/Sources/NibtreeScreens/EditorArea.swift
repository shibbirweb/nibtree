import NibtreeKit
import NibtreeTokens
import NibtreeUI
import SwiftUI

/// The room of the editors (`src/lib/views/EditorGroupContent.svelte`): the tabs over what the one in front shows, or
/// ways to start while nothing is open. Only it looks at the tabs, so opening and closing one draws no panel again.
struct EditorArea: View {
    let store: WorkspaceStore
    let tabs: TabsStore
    let settings: SettingsStore
    let chrome: WindowChrome
    let commands: @MainActor () -> CommandRunner?

    var body: some View {
        // One group until part 18.
        let group = tabs.groups.focused
        NStack(gap: .none, grow: true, surface: .editor) {
            if group.tabs.isEmpty {
                StartScreen(store: store, settings: settings, commands: commands)
            } else {
                EditorTabs(tabs: tabs, group: group, settings: settings, chrome: chrome)
                if let shown = group.active {
                    TabContent(tabPath: shown, group: group, store: store, tabs: tabs)
                        .id(PathKey(shown))
                }
            }
        }
    }
}

/// What a tab shows. A part of the plan that brings a kind of tab gives it a view here.
private struct TabContent: View {
    let tabPath: String
    let group: EditorGroup
    let store: WorkspaceStore
    let tabs: TabsStore
    @State private var isGone = false

    var body: some View {
        if TabKind.isFile(tabPath) {
            file.task(id: store.listingVersion) { isGone = await tabs.isGone(tabPath) }
        } else {
            NSpacer()
        }
    }

    /// Which file it is, until part 17 shows its text. One that was renamed or deleted elsewhere keeps its tab.
    @ViewBuilder
    private var file: some View {
        if isGone {
            NEmptyState(title: "This file no longer exists on disk.") {
                NButton("Close", action: { close() })
            }
        } else {
            NEmptyState(title: FilePath.split(tabPath).name, hint: tabPath, icon: .file, titleTone: .dim)
        }
    }

    private func close() {
        Task {
            await tabs.close([tabPath], in: group.id)
        }
    }
}

/// The editor area without a tab (`src/lib/views/EmptyMain.svelte`): what a person may want to do first.
private struct StartScreen: View {
    let store: WorkspaceStore
    let settings: SettingsStore
    let commands: @MainActor () -> CommandRunner?

    var body: some View {
        NStack(gap: .mdPlus, padding: .xl, align: .center, justify: .center, grow: true) {
            NLogo(size: .soft)
            NText(store.workspace?.name ?? AppInfo.name, variant: .title)
            NStack(gap: .xs) {
                ForEach(StartAction.all(settings.customKeys), id: \.label) { action in
                    row(action)
                }
            }
        }
    }

    private func row(_ action: StartAction) -> some View {
        let isDisabled = action.command.map { !(commands()?.has($0) ?? false) } ?? false
        return NRow(size: .entry, disabled: isDisabled, action: { run(action) }) {
            NIcon(Self.icon(action.icon), size: .regular, tone: .dim)
            NStack(grow: true) {
                NText(action.label, tone: .dim)
            }
            if let keys = action.keys {
                NText(keys, tone: .faint, size: .small)
            }
        }
    }

    private func run(_ action: StartAction) {
        if let command = action.command {
            commands()?.run(command)
        } else {
            settings.update { $0.showPanel(.files) }
        }
    }

    private static func icon(_ icon: StartAction.Icon) -> GMIconName {
        switch icon {
        case .changes: .gitCompare
        case .log: .history
        case .files: .listTree
        case .file: .file
        case .search: .search
        case .navigation: .chevronsRight
        }
    }
}
