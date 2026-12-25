import NibtreeKit
import NibtreeUI
import SwiftUI

/// Everything inside a main window (`src/lib/views/Workspace.svelte`): the header, the Changes list, the editor area
/// and the status bar.
public struct MainScreen: View {
    private let store: WorkspaceStore
    private let changes: ChangesStore
    private let settings: SettingsStore
    private let chrome: WindowChrome
    private let openFolder: () -> Void

    /// `openFolder` asks for a folder and opens it.
    public init(
        store: WorkspaceStore, changes: ChangesStore = ChangesStore(), settings: SettingsStore,
        chrome: WindowChrome = WindowChrome(), openFolder: @escaping () -> Void = {}
    ) {
        self.store = store
        self.changes = changes
        self.settings = settings
        self.chrome = chrome
        self.openFolder = openFolder
    }

    public var body: some View {
        let isOpen = !store.folders.isEmpty
        NAppShell(
            header: { MainHeader(store: store, controlsInBar: chrome.controlsInBar, openFolder: openFolder) },
            banners: {
                if let problem = settings.problem {
                    ProblemBanner(title: problem.title, detail: problem.detail) { settings.dismissProblem() }
                }
                if let problem = store.problem {
                    ProblemBanner(title: problem.title, detail: problem.detail) { store.dismiss(problem) }
                }
            },
            sidebar: {
                if isOpen {
                    ChangesPanel(store: store, changes: changes)
                }
            },
            editor: { EditorArea(store: store, openFolder: openFolder) },
            statusBar: { MainStatusBar(store: store) }
        )
        // The window's title bar is clear and lies over the shell, which draws up to the top edge.
        .ignoresSafeArea()
        .nibtreeTheme(
            light: settings.preferences[Preferences.lightColorTheme],
            dark: settings.preferences[Preferences.darkColorTheme])
        .environment(\.nibtreeStill, chrome.isStill)
    }
}

/// What a window tells its screen.
@MainActor
@Observable
public final class WindowChrome {
    /// The window's own buttons are over the header; in full screen they are not.
    public internal(set) var controlsInBar = true

    /// Nothing moves or fades: the window is drawn for a picture.
    let isStill: Bool

    public init(isStill: Bool = false) {
        self.isStill = isStill
    }
}

/// Something that went wrong, over the panels until it works again or is closed.
private struct ProblemBanner: View {
    let title: String
    let detail: String
    let dismiss: () -> Void

    var body: some View {
        NNotice("\(title): \(detail)", tone: .danger, variant: .banner) {
            NIconButton(icon: .x, label: "Close", iconSize: .normal, size: .compact, action: dismiss)
        }
    }
}

/// The room of the editors, which come with later parts.
private struct EditorArea: View {
    let store: WorkspaceStore
    let openFolder: () -> Void

    var body: some View {
        NStack(gap: .none, grow: true, surface: .editor) {
            content
        }
    }

    @ViewBuilder
    private var content: some View {
        if let folderPath = store.openingFolder {
            NEmptyState(
                title: OpeningProgress.title(folderPaths: [folderPath]), hint: "Looking for repositories...",
                delayed: true)
        } else if store.folders.isEmpty {
            NEmptyState(title: "Open a folder to start") {
                NButton("Open Folder...", variant: .primary, action: openFolder)
            }
        } else if store.repositories.isEmpty {
            NEmptyState(title: "This folder has no git repository yet.", titleTone: .dim)
        } else if store.changeCount > 0 || store.statuses.count < store.repositories.count {
            NSpacer()
        } else {
            NEmptyState(
                title: store.repositories.count > 1
                    ? "No changes in \(store.repositories.count) repositories" : "Working tree clean",
                hint: "There are no changes to commit.", icon: .check, iconStyle: .circle, iconTone: .success,
                strong: true)
        }
    }
}
