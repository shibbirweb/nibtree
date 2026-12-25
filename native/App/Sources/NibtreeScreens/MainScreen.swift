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
    private let perform: @MainActor (HeaderMenuItem.Action) -> Void

    /// `perform` does what the header's menus and the buttons of an empty window say.
    public init(
        store: WorkspaceStore, changes: ChangesStore = ChangesStore(), settings: SettingsStore,
        chrome: WindowChrome = WindowChrome(),
        perform: @escaping @MainActor (HeaderMenuItem.Action) -> Void = { _ in }
    ) {
        self.store = store
        self.changes = changes
        self.settings = settings
        self.chrome = chrome
        self.perform = perform
    }

    public var body: some View {
        let isOpen = !store.folders.isEmpty
        NAppShell(
            header: { MainHeader(store: store, settings: settings, chrome: chrome, perform: perform) },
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
            editor: { EditorArea(store: store) { perform(.openFolder) } },
            statusBar: { MainStatusBar(store: store) }
        )
        .overlay { OpeningCard(card: store.openingCard) }
        .overlay {
            if chrome.isShortcutsOpen {
                ShortcutsWindow(custom: settings.preferences[Preferences.keybindings], chrome: chrome)
            }
        }
        .overlay { ContextMenuHost(chrome: chrome) }
        .nibtreePopovers()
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

    /// The menu of the header that is open.
    public var openMenu: HeaderMenu?

    /// The menu that a right click opened.
    public internal(set) var contextMenu: WindowContextMenu?

    /// Help > Keyboard Shortcuts is open.
    public var isShortcutsOpen = false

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
        NNotice(detail.isEmpty ? title : "\(title): \(detail)", tone: .danger, variant: .banner) {
            NIconButton(icon: .x, label: "Close", iconSize: .normal, size: .compact, action: dismiss)
        }
    }
}

/// The card over the window while a folder opens (`src/lib/views/OpeningProgress.svelte`). A quick opening shows none.
private struct OpeningCard: View {
    let card: OpeningProgress.Card?
    @State private var isVisible = false
    @State private var isSlow = false

    var body: some View {
        // Always there, as an empty view would not run the task.
        ZStack {
            if let card, isVisible {
                NLoadingOverlay(
                    title: card.title, step: card.step, hint: isSlow ? OpeningProgress.slowHint : "")
            }
        }
        .task(id: card != nil) {
            (isVisible, isSlow) = (false, false)
            guard card != nil else {
                return
            }
            try? await Task.sleep(for: OpeningProgress.cardDelay)
            isVisible = !Task.isCancelled
            try? await Task.sleep(for: OpeningProgress.hintDelay - OpeningProgress.cardDelay)
            isSlow = !Task.isCancelled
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
        if store.folders.isEmpty {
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
