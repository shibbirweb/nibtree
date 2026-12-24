import AppKit

/// Keeps a window's close, minimize and zoom buttons where the current app has them (`trafficLightPosition` in
/// `src-tauri/tauri.conf.json`), the way its window library does (`inset_traffic_lights` in tao). AppKit puts them back
/// when the window changes its size, leaves full screen or gets another title, sometimes only with its next layout.
@MainActor
final class WindowButtons: NSObject {
    static let position = CGPoint(x: 14, y: 23.5)

    private weak var window: NSWindow?
    private let buttons: [NSButton]
    /// From one button to the next, as AppKit has them.
    private let step: CGFloat
    /// Moving a button tells of it at once, before the next one is in its place.
    private var isPlacing = false

    init(of window: NSWindow) {
        self.window = window
        let kinds: [NSWindow.ButtonType] = [.closeButton, .miniaturizeButton, .zoomButton]
        buttons = kinds.compactMap { window.standardWindowButton($0) }
        step = buttons.count > 1 ? buttons[1].frame.minX - buttons[0].frame.minX : 0
        super.init()
        let changes = [
            NSWindow.didResizeNotification, NSWindow.didExitFullScreenNotification, NSWindow.didEndSheetNotification,
            NSWindow.didBecomeKeyNotification, NSWindow.didResignKeyNotification,
            NSWindow.didChangeBackingPropertiesNotification,
        ]
        for name in changes {
            NotificationCenter.default.addObserver(
                self, selector: #selector(windowChanged(_:)), name: name, object: window)
        }
        // The buttons and their bar tell when AppKit moves them.
        var views: [NSView] = buttons
        if let titleBar {
            views.append(titleBar)
        }
        for view in views {
            view.postsFrameChangedNotifications = true
            NotificationCenter.default.addObserver(
                self, selector: #selector(windowChanged(_:)), name: NSView.frameDidChangeNotification, object: view)
        }
        place()
    }

    /// The view around the title bar, which lies over the window's content.
    private var titleBar: NSView? { buttons.first?.superview?.superview }

    @objc private func windowChanged(_ notification: Notification) {
        place()
    }

    func place() {
        // In full screen the buttons are in a bar of the system's own.
        guard !isPlacing, let window, !window.styleMask.contains(.fullScreen), let titleBar, let close = buttons.first
        else {
            return
        }
        isPlacing = true
        defer { isPlacing = false }
        var bar = titleBar.frame
        bar.size.height = close.frame.height + Self.position.y
        bar.origin.y = window.frame.height - bar.height
        titleBar.frame = bar
        for (index, button) in buttons.enumerated() {
            button.setFrameOrigin(NSPoint(x: Self.position.x + CGFloat(index) * step, y: button.frame.minY))
        }
    }
}
