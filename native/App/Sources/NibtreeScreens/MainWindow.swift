import AppKit
import NibtreeKit
import SwiftUI

/// A main window with a workspace of its own: the shell fills it, also under its clear title bar.
@MainActor
public final class MainWindow: NSWindow {
    public static let defaultSize = NSSize(width: 1400, height: 880)
    public static let smallestSize = NSSize(width: 960, height: 600)

    public let store: WorkspaceStore
    public let changes = ChangesStore()
    private let client: CoreClient
    private let windowLabel: String
    private let chrome: WindowChrome
    private let isPicture: Bool
    private var buttons: WindowButtons?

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
        super.init(
            contentRect: NSRect(origin: .zero, size: Self.defaultSize),
            styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
            backing: .buffered, defer: false)
        title = windowTitle
        titleVisibility = .hidden
        titlebarAppearsTransparent = true
        // Swift owns the window: AppKit must not release it a second time when it closes.
        isReleasedWhenClosed = false
        let screen = MainScreen(store: store, changes: changes, chrome: chrome) { [weak self] in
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
        client.releaseWindow(windowLabel)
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
