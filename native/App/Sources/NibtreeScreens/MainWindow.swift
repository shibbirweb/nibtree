import AppKit
import SwiftUI

/// A main window: the shell fills it, also under its clear title bar.
@MainActor
public final class MainWindow: NSWindow {
    public static let defaultSize = NSSize(width: 1400, height: 880)
    public static let smallestSize = NSSize(width: 960, height: 600)

    public init(named windowTitle: String) {
        super.init(
            contentRect: NSRect(origin: .zero, size: Self.defaultSize),
            styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
            backing: .buffered, defer: false)
        title = windowTitle
        titleVisibility = .hidden
        titlebarAppearsTransparent = true
        // Swift owns the window: AppKit must not release it a second time when it closes.
        isReleasedWhenClosed = false
        let hostingView = NSHostingView(rootView: MainScreen())
        // The window sets its own sizes; by default the hosting view would replace them with the content's.
        hostingView.sizingOptions = []
        contentView = hostingView
        contentMinSize = Self.smallestSize
        setContentSize(Self.defaultSize)
        center()
    }
}

func brokenOnPurpose() -> Int {
    "not a number"
}

func warnsOnPurpose() {
    let neverUsed = 1
}
