import AppKit
import NibtreeKit
import NibtreeUI
import SwiftUI

/// A main window with a workspace of its own: the shell fills it, also under its clear title bar.
@MainActor
public final class MainWindow: NSWindow {
    public static let defaultSize = NSSize(width: 1400, height: 880)
    public static let smallestSize = NSSize(width: 960, height: 600)

    public let store: WorkspaceStore
    public let changes = ChangesStore()
    public let files: FilesStore
    public let tabs: TabsStore
    /// What is behind the tabs.
    public let texts: FilesInEditor
    /// The popups that search.
    public let popups: WindowPopups
    public let navigation: NavigationStore
    /// The lists of the path over a file.
    public let bar: NavigationBar
    public let settings: SettingsStore
    public let opener: WindowOpener
    /// What it asks, and what it tells.
    public let dialogs = WindowDialogs()
    public let messages: WindowMessages
    var screenFollower = ScreenFollower()
    private var shiftListener: ShiftListener?
    /// What the header's menu asks of whoever makes the windows.
    var openNewWindow: () -> Void = {}
    var openFolderInNewWindow: () -> Void = {}
    var openContentInNewWindow: (WindowContent) -> Void = { _ in }
    /// Hears the settings each time they apply.
    var settingsApplied: (SettingsStore) -> Void = { _ in }
    /// What the menu bar's items do in this window.
    private(set) lazy var commands = CommandRunner(window: self)
    /// What answers the tools of the MCP server.
    private(set) lazy var tools = makeTools()
    /// Whether it acts on a call for all windows.
    var isFirstWindow: () -> Bool = { true }
    let windowLabel: String
    let client: CoreClient
    let chrome: WindowChrome
    private let isPicture: Bool
    private let shareLook: @MainActor (Preferences) -> Void
    private var buttons: WindowButtons?
    private var loading: Task<Void, Never>?
    private var closing: Task<Void, Never>?

    /// `windowLabel` is the window's name in the core. `isPicture` is for a window that is drawn into a picture: two
    /// pixels for each point whatever the screen has, and nothing moves in it. `shareLook` gets the settings that all
    /// windows share, once this one has read them.
    public init(
        named windowTitle: String, client: CoreClient, windowLabel: String = CoreClient.mainWindow,
        isPicture: Bool = false, shareLook: @escaping @MainActor (Preferences) -> Void = SharedLook.use
    ) {
        self.client = client
        self.windowLabel = windowLabel
        self.isPicture = isPicture
        self.shareLook = shareLook
        chrome = WindowChrome(isStill: isPicture)
        store = WorkspaceStore(client: client, windowLabel: windowLabel)
        files = FilesStore(workspace: store)
        settings = SettingsStore(client: client, windowLabel: windowLabel)
        tabs = TabsStore(workspace: store, settings: settings)
        texts = FilesInEditor(tabs: tabs, makeText: EditorDocument.make)
        popups = WindowPopups(texts: texts)
        navigation = NavigationStore(texts: texts)
        bar = NavigationBar(texts: texts)
        opener = WindowOpener(client: client, windowLabel: windowLabel, store: store, settings: settings)
        messages = WindowMessages(store: store, settings: settings)
        super.init(
            contentRect: NSRect(origin: .zero, size: Self.defaultSize),
            styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
            backing: .buffered, defer: false)
        title = windowTitle
        titleVisibility = .hidden
        titlebarAppearsTransparent = true
        // Swift owns the window: AppKit must not release it a second time when it closes.
        isReleasedWhenClosed = false
        let screen = MainScreen(
            store: store, changes: changes, files: files, tabs: tabs, texts: texts, settings: settings,
            chrome: chrome, dialogs: dialogs, messages: messages, popups: popups,
            navigation: navigation, bar: bar,
            perform: { [weak self] in self?.perform($0) },
            pickRepository: { [weak self] in
                Task { [weak self] in
                    await self?.pickRepository()
                }
            },
            openLink: { [weak self] in self?.open($0) }, commands: { [weak self] in self?.commands })
        let hostingView = WindowContentView(rootView: screen)
        // The window sets its own sizes; by default the hosting view would replace them with the content's.
        hostingView.sizingOptions = []
        contentView = hostingView
        contentMinSize = Self.smallestSize
        setContentSize(Self.defaultSize)
        center()
        buttons = WindowButtons(of: self)
        for name in [NSWindow.willEnterFullScreenNotification, NSWindow.didExitFullScreenNotification] {
            NotificationCenter.default.addObserver(
                self, selector: #selector(fullScreenChanged(_:)), name: name, object: self)
        }
        NotificationCenter.default.addObserver(
            self, selector: #selector(becameActive(_:)), name: NSWindow.didBecomeKeyNotification, object: self)
        NotificationCenter.default.addObserver(
            self, selector: #selector(leftKey(_:)), name: NSWindow.didResignKeyNotification, object: self)
        opener.showTitle = { [weak self] in self?.showTitle($0) }
        connectFiles()
        connectPopups()
        connectNavigation()
        connectChanges()
        connectKeyboard()
        shiftListener = ShiftListener(in: self) { [weak self] in self?.popups.openSearch() }
        followSettings()
        followScreen()
        answerTools()
    }

    /// Shows the window once it has the settings, so that it never opens in the colors of others.
    public func show() async {
        await loadSettings(within: .seconds(1))
        Presence.show(self)
    }

    /// Reads the settings and applies them. When the time is up it goes on with the defaults; they still apply when
    /// they come.
    public func loadSettings(within limit: Duration) async {
        await TimeLimit.wait(limit, for: readSettings())
        apply(settings.preferences, areRead: settings.isLoaded)
    }

    /// Reads the settings, once however often it is asked for.
    func readSettings() -> Task<Void, Never> {
        if let loading {
            return loading
        }
        let task = Task { [settings] in
            await settings.load()
        }
        loading = task
        return task
    }

    /// Puts the window where the core wants it. A frame is the content too, which lies under the title bar.
    func place(at start: WindowStart) {
        let size = start.size ?? WindowSize(width: Self.defaultSize.width, height: Self.defaultSize.height)
        guard let position = start.position else {
            setContentSize(NSSize(width: size.width, height: size.height))
            center()
            return
        }
        let place = WindowPlaces.frame(position: position, size: size, firstScreenHeight: Self.firstScreenHeight)
        setFrame(NSRect(x: place.x, y: place.y, width: place.width, height: place.height), display: false)
    }

    /// Where it is now, as the core counts.
    var placeInBook: WindowBounds {
        WindowPlaces.inBook(frame: WindowBounds(frame), firstScreenHeight: Self.firstScreenHeight)
    }

    /// The first screen has the menu bar, and AppKit counts from its lower left corner.
    private static var firstScreenHeight: Double {
        NSScreen.screens.first.map { Double($0.frame.height) } ?? 0
    }

    /// Opens what the window was made for.
    func begin(_ start: WindowStart, launchPath: String?) async {
        chrome.isStarting = true
        await opener.begin(start, launchPath: launchPath, loading: readSettings())
        chrome.isStarting = false
    }

    /// The Window menu lists it by this name. AppKit moves the buttons when it changes.
    private func showTitle(_ text: String) {
        title = text
        buttons?.place()
    }

    /// Applies the settings now and after every change.
    private func followSettings() {
        let (preferences, areRead) = withObservationTracking {
            (settings.preferences, settings.isLoaded)
        } onChange: { [weak self] in
            Task { @MainActor [weak self] in
                self?.followSettings()
            }
        }
        apply(preferences, areRead: areRead)
    }

    /// What SwiftUI cannot do for the whole window: light or dark, which its menus and sheets follow too, and the
    /// fonts and file icons, which all windows share. The screen takes the color themes itself.
    private func apply(_ preferences: Preferences, areRead: Bool) {
        // The defaults of a window that is still reading would change the letters of all the others for a moment.
        if areRead {
            shareLook(preferences)
        }
        settingsApplied(settings)
        // A picture is drawn in both.
        guard !isPicture else {
            return
        }
        let name: NSAppearance.Name? =
            switch preferences[Preferences.theme] {
            case .system: nil
            case .light: .aqua
            case .dark: .darkAqua
            }
        if appearance?.name != name {
            appearance = name.flatMap { NSAppearance(named: $0) }
        }
    }

    /// Waits until the settings are written and the core knows what the window shows, but not for a core that does not
    /// answer.
    public func saveAll() async {
        await texts.keepAll()
        tabs.saveNow()
        await saveSettings()
        await TimeLimit.wait(.seconds(2), for: Task { await opener.finish() })
    }

    func saveSettings() async {
        if let closing {
            await closing.value
        } else {
            await TimeLimit.wait(.seconds(2), for: Task { await settings.flush() })
        }
    }

    /// A CI machine's screen has one pixel for each point, and views draw as sharply as their window says.
    public override var backingScaleFactor: CGFloat {
        isPicture ? WindowPicture.scale : super.backingScaleFactor
    }

    /// The screen of a CI machine is smaller than the window, which would shrink to fit it.
    public override func constrainFrameRect(_ frameRect: NSRect, to screen: NSScreen?) -> NSRect {
        isPicture ? frameRect : super.constrainFrameRect(frameRect, to: screen)
    }

    /// AppKit gives a new window's first field the keyboard. A picture has none, as in the current app's.
    public override func makeFirstResponder(_ responder: NSResponder?) -> Bool {
        isPicture && responder != nil ? false : super.makeFirstResponder(responder)
    }

    /// The menu of its header that is open.
    public var openMenu: HeaderMenu? {
        get { chrome.openMenu }
        set { chrome.openMenu = newValue }
    }

    /// The welcome screen's page and search.
    public var welcome: WelcomeState { chrome.welcome }

    /// Help > Keyboard Shortcuts.
    public var isShortcutsOpen: Bool {
        get { chrome.isShortcutsOpen }
        set { chrome.isShortcutsOpen = newValue }
    }

    public override func close() {
        opener.close()
        popups.close()
        bar.close()
        shiftListener?.stop()
        tools.close()
        dialogs.close()
        if closing == nil {
            closing = Task { [settings, client, windowLabel] in
                await TimeLimit.wait(.seconds(2), for: Task { await settings.close() })
                client.releaseWindow(windowLabel)
            }
        }
        super.close()
    }

    @objc private func becameActive(_ notification: Notification) {
        texts.windowBecameActive()
        Task {
            await store.windowBecameActive()
        }
    }

    @objc private func leftKey(_ notification: Notification) {
        texts.windowLeft()
        shiftListener?.reset()
    }

    @objc private func fullScreenChanged(_ notification: Notification) {
        chrome.controlsInBar = notification.name == NSWindow.didExitFullScreenNotification
    }
}

extension WindowBounds {
    init(_ frame: NSRect) {
        self.init(x: frame.minX, y: frame.minY, width: frame.width, height: frame.height)
    }
}
