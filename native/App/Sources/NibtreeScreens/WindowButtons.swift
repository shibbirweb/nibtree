import AppKit

/// Keeps a window's close, minimize and zoom buttons where the current app has them (`trafficLightPosition` in
/// `src-tauri/tauri.conf.json`), the way its window library does (`inset_traffic_lights` in tao). AppKit puts them back
/// when the window changes its size, leaves full screen or gets another title.
@MainActor
final class WindowButtons: NSObject {
    static let position = CGPoint(x: 14, y: 23.5)

    private weak var window: NSWindow?

    init(of window: NSWindow) {
        self.window = window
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
        place()
    }

    @objc private func windowChanged(_ notification: Notification) {
        place()
    }

    func place() {
        // In full screen the buttons are in a bar of the system's own.
        guard let window, !window.styleMask.contains(.fullScreen),
            let close = window.standardWindowButton(.closeButton),
            let minimize = window.standardWindowButton(.miniaturizeButton),
            let zoom = window.standardWindowButton(.zoomButton), let titleBar = close.superview?.superview
        else {
            return
        }
        var bar = titleBar.frame
        bar.size.height = close.frame.height + Self.position.y
        bar.origin.y = window.frame.height - bar.height
        titleBar.frame = bar
        let step = minimize.frame.minX - close.frame.minX
        for (index, button) in [close, minimize, zoom].enumerated() {
            button.setFrameOrigin(NSPoint(x: Self.position.x + CGFloat(index) * step, y: button.frame.minY))
        }
    }
}
