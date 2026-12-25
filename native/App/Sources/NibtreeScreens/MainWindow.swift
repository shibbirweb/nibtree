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
    public let settings: SettingsStore
    private let client: CoreClient
    private let windowLabel: String
    private let chrome: WindowChrome
    private let isPicture: Bool
    private var buttons: WindowButtons?
    private var closing: Task<Void, Never>?

    /// `windowLabel` is the window's name in the core. `isPicture` is for a window that is drawn into a picture: two
    /// pixels for each point whatever the screen has, and nothing moves in it.
    public init(
        named windowTitle: String, client: CoreClient, windowLabel: String = CoreClient.mainWindow,
        isPicture: Bool = false
    ) {
        self.client = client
        self.windowLabel = windowLabel
        self.isPicture = isPicture
        chrome = WindowChrome(isStill: isPicture)
        store = WorkspaceStore(client: client, windowLabel: windowLabel)
        settings = SettingsStore(client: client, windowLabel: windowLabel)
        super.init(
            contentRect: NSRect(origin: .zero, size: Self.defaultSize),
            styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
            backing: .buffered, defer: false)
        title = windowTitle
        titleVisibility = .hidden
        titlebarAppearsTransparent = true
        // Swift owns the window: AppKit must not release it a second time when it closes.
        isReleasedWhenClosed = false
        let screen = MainScreen(store: store, changes: changes, settings: settings, chrome: chrome) { [weak self] in
            self?.chooseFolder(nil)
        }
        let hostingView = NSHostingView(rootView: screen)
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
        followSettings()
    }

    /// Shows the window once it has the settings, so that it never opens in the colors of others.
    public func show() async {
        await loadSettings(within: .seconds(1))
        makeKeyAndOrderFront(nil)
    }

    /// Reads the settings and applies them. When the time is up it goes on with the defaults; they still apply when
    /// they come.
    public func loadSettings(within limit: Duration) async {
        await TimeLimit.wait(limit, for: Task { await settings.load() })
        apply(settings.preferences)
    }

    /// Applies the settings now and after every change.
    private func followSettings() {
        let preferences = withObservationTracking {
            settings.preferences
        } onChange: { [weak self] in
            Task { @MainActor [weak self] in
                self?.followSettings()
            }
        }
        apply(preferences)
    }

    /// What SwiftUI cannot do for the whole window: light or dark, which its menus and sheets follow too, and the
    /// fonts, which all windows share. The screen takes the color themes itself.
    private func apply(_ preferences: Preferences) {
        NTypography.use(
            codeFont: preferences[Preferences.editorFontFamily],
            uiSize: CGFloat(preferences[Preferences.uiFontSize]))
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

    /// Waits until the settings are written, but not for a core that does not answer.
    public func saveSettings() async {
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

    /// File > Open Folder...
    @objc public func chooseFolder(_ sender: Any?) {
        guard attachedSheet == nil else {
            return
        }
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.allowsMultipleSelection = false
        panel.beginSheetModal(for: self) { [weak self] response in
            if response == .OK, let folder = panel.url {
                self?.open(folderPath: folder.path)
            }
        }
    }

    public func open(folderPath: String) {
        Task {
            await store.open(folderPath: folderPath)
        }
    }

    public override func close() {
        store.close()
        if closing == nil {
            closing = Task { [settings, client, windowLabel] in
                await TimeLimit.wait(.seconds(2), for: Task { await settings.close() })
                client.releaseWindow(windowLabel)
            }
        }
        super.close()
    }

    @objc private func becameActive(_ notification: Notification) {
        Task {
            await store.windowBecameActive()
        }
    }

    @objc private func fullScreenChanged(_ notification: Notification) {
        chrome.controlsInBar = notification.name == NSWindow.didExitFullScreenNotification
    }
}
