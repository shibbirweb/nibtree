import AppKit
import NibtreeKit
import NibtreeUI
import SwiftUI

/// Everything inside a main window: the welcome screen while no folder is open, else the shell
/// (`src/lib/views/Workspace.svelte`) with the header, both activity bars, a panel at each side, the editor area and
/// the status bar.
public struct MainScreen: View {
    private let store: WorkspaceStore
    private let changes: ChangesStore
    private let files: FilesStore
    private let tabs: TabsStore
    private let texts: FilesInEditor
    private let settings: SettingsStore
    private let chrome: WindowChrome
    private let dialogs: WindowDialogs
    private let messages: WindowMessages
    private let popups: WindowPopups
    private let navigation: NavigationStore
    private let bar: NavigationBar
    private let perform: @MainActor (HeaderMenuItem.Action) -> Void
    private let pickRepository: @MainActor () -> Void
    private let openLink: @MainActor (HelpLink) -> Void
    private let commands: @MainActor () -> CommandRunner?

    /// `perform` does what the header's menus and the welcome screen say, `commands` what the window's commands do.
    init(
        store: WorkspaceStore, changes: ChangesStore = ChangesStore(), files: FilesStore? = nil,
        tabs: TabsStore? = nil, texts: FilesInEditor? = nil, settings: SettingsStore,
        chrome: WindowChrome = WindowChrome(), dialogs: WindowDialogs = WindowDialogs(),
        messages: WindowMessages? = nil, popups: WindowPopups? = nil,
        navigation: NavigationStore? = nil, bar: NavigationBar? = nil,
        perform: @escaping @MainActor (HeaderMenuItem.Action) -> Void = { _ in },
        pickRepository: @escaping @MainActor () -> Void = {},
        openLink: @escaping @MainActor (HelpLink) -> Void = { _ in },
        commands: @escaping @MainActor () -> CommandRunner? = { nil }
    ) {
        self.dialogs = dialogs
        self.messages = messages ?? WindowMessages(store: store, settings: settings)
        self.pickRepository = pickRepository
        self.openLink = openLink
        self.store = store
        self.changes = changes
        self.files = files ?? FilesStore(workspace: store)
        let tabs = tabs ?? TabsStore(workspace: store, settings: settings)
        self.tabs = tabs
        let texts = texts ?? FilesInEditor(tabs: tabs, makeText: EditorDocument.make)
        self.texts = texts
        self.popups = popups ?? WindowPopups(texts: texts)
        self.navigation = navigation ?? NavigationStore(texts: texts)
        self.bar = bar ?? NavigationBar(texts: texts)
        self.commands = commands
        self.settings = settings
        self.chrome = chrome
        self.perform = perform
    }

    public var body: some View {
        content
        .overlay {
            PopupHost(popups: popups, files: files, tabs: tabs, settings: settings) { commands()?.run($0) }
        }
        .overlay { OpeningCard(card: store.openingCard) }
        .overlay {
            if chrome.isShortcutsOpen {
                ShortcutsWindow(
                    custom: settings.preferences[Preferences.keybindings], chrome: chrome, openLink: openLink)
            }
        }
        .overlay { DialogHost(dialogs: dialogs, isStill: chrome.isStill) }
        .overlay { MessageToasts(messages: messages) }
        .overlay { ContextMenuHost(chrome: chrome) }
        .nibtreePopovers()
        // The window's title bar is clear and lies over the shell, which draws up to the top edge.
        .ignoresSafeArea()
        .nibtreeTheme(
            light: settings.preferences[Preferences.lightColorTheme],
            dark: settings.preferences[Preferences.darkColorTheme])
        .environment(\.nibtreeStill, chrome.isStill)
    }

    @ViewBuilder
    private var content: some View {
        if !store.folders.isEmpty {
            shell
        } else if chrome.isStarting {
            // What the window is for is on its way: no welcome screen flashes before it.
            WelcomeFrame(chrome: chrome) { EmptyView() }
        } else {
            WelcomeScreen(
                store: store, settings: settings, chrome: chrome, messages: messages,
                isCovered: chrome.isShortcutsOpen || dialogs.active != nil || store.openingCard != nil,
                perform: perform, openLink: openLink)
        }
    }

    private var isRounded: Bool { settings.preferences[Preferences.roundedPanels] }

    /// The project's color, in the header and behind the rounded panels.
    private var tint: NProjectTint {
        let color = ProjectColor.ofHeader(
            isOn: settings.preferences[Preferences.projectColorHeader], workspaceId: store.workspace?.id)
        return switch color {
        case nil: .none
        case .blue: .blue
        case .green: .green
        case .magenta: .magenta
        case .cyan: .cyan
        case .red: .red
        }
    }

    private var shell: some View {
        NAppShell(
            look: isRounded ? .rounded : .flat, tint: tint, sidebarWidth: size(\.leftWidth),
            rightWidth: size(\.rightWidth), bottomHeight: size(\.terminalHeight),
            rightLabel: settings.state.rightPanel.resizeLabel, bottomLabel: "Resize terminal panel",
            oncommit: { [settings] in settings.keepLayout() },
            header: {
                MainHeader(
                    store: store, settings: settings, navigation: navigation, chrome: chrome, tint: tint,
                    perform: perform)
            },
            banners: { WindowBanners(store: store, settings: settings) },
            leftBar: { bar(.left, isShown: settings.state.isLeftBarVisible) },
            sidebar: { panel(.left) },
            editor: {
                EditorArea(
                    store: store, tabs: tabs, files: texts, settings: settings, bar: bar, chrome: chrome,
                    commands: commands)
            },
            right: { panel(.right) },
            rightBar: { bar(.right, isShown: settings.state.isRightBarVisible) },
            statusBar: { statusBar }
        )
    }

    private var statusBar: some View {
        MainStatusBar(
            store: store, changes: changes, tabs: tabs, texts: texts, settings: settings,
            notifications: messages.notifications,
            chrome: chrome, look: isRounded ? .rounded : .flat, pickRepository: pickRepository, openLink: openLink)
    }

    /// A panel's size: a drag changes it on the screen, and saves it once at its end.
    private func size(_ size: WritableKeyPath<WindowState, Double> & Sendable) -> Binding<Double> {
        Binding { [settings] in
            settings.state[keyPath: size]
        } set: { [settings] points in
            settings.adjust { $0[keyPath: size] = points }
        }
    }

    /// What a side shows; nothing leaves its room to the editors.
    @ViewBuilder
    private func panel(_ side: WindowSide) -> some View {
        if let panel = settings.state.panels[side] {
            PanelContent(
                panel: panel, store: store, changes: changes, files: files, settings: settings, messages: messages,
                chrome: chrome, addFolder: { perform(.addFolder) })
        }
    }

    @ViewBuilder
    private func bar(_ side: WindowSide, isShown: Bool) -> some View {
        if isShown {
            WindowActivityBar(side: side, inputs: activity, settings: settings, chrome: chrome)
        }
    }

    private var activity: ActivityInputs {
        var inputs = ActivityInputs()
        inputs.layout = settings.state.activityLayout
        inputs.shownPanels = settings.state.panels.shown
        inputs.changes = store.changeCount
        inputs.conflicts = store.conflictCount
        inputs.notifications = messages.notifications.list.entries.count
        inputs.unread = messages.notifications.list.unreadAlerts
        inputs.hasUnreadError = messages.notifications.list.hasUnreadError
        inputs.doNotDisturb = settings.preferences[Preferences.notificationsDoNotDisturb]
        inputs.custom = settings.customKeys
        return inputs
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

    /// Keys that came before the view they are for.
    let earlyKeys = EarlyKeys<NSEvent>()

    /// The menu that a right click opened.
    public internal(set) var contextMenu: WindowContextMenu?

    /// Counts how often each group's strip was given the keyboard.
    var stripTurns: [Int: Int] = [:]

    /// The window was just made, and what it is for did not open yet.
    var isStarting = false

    /// What shows while no folder is open.
    public let welcome = WelcomeState()

    /// Help > Keyboard Shortcuts is open.
    public var isShortcutsOpen = false

    /// Nothing moves or fades: the window is drawn for a picture.
    let isStill: Bool

    public init(isStill: Bool = false) {
        self.isStill = isStill
    }
}

/// What went wrong and stands in the window until it works again or is closed.
struct WindowBanners: View {
    let store: WorkspaceStore
    let settings: SettingsStore

    var body: some View {
        if let problem = settings.problem {
            ProblemBanner(title: problem.title, detail: problem.detail) { settings.dismissProblem() }
        }
        if let problem = store.banner {
            ProblemBanner(title: problem.title, detail: problem.detail) { store.dismiss(problem) }
        }
    }
}

/// One of them, over the panels.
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
