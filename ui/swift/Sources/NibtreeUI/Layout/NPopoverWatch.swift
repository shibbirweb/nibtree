import AppKit

/// Closes an open popover on Escape and on a press outside it and its trigger, like Popover.svelte's window listeners:
/// it sees the app's events while the panel shows. A press goes on to what it hit; Escape does not.
@MainActor
final class NPopoverWatch {
    /// Where the trigger and the panel are, in their window's content from its top left.
    var trigger = CGRect.null
    var panel = CGRect.null
    let keyboard = NWindowLayerFocus()
    private weak var window: NSWindow?
    private var monitor: Any?
    /// Closes the popover, told whether Escape did it.
    private var close: ((_ byEscape: Bool) -> Void)?

    private static let escapeKey: UInt16 = 53

    /// The window a popover opens in: the one with the keyboard, or at launch, before any has it, one on screen.
    static var currentWindow: NSWindow? {
        NSApp?.keyWindow ?? NSApp?.windows.first { $0.isVisible }
    }

    /// Without a window (a picture being drawn) there is nothing to watch.
    func start(in window: NSWindow?, remembering: Bool, close: @escaping (_ byEscape: Bool) -> Void) {
        stop()
        guard let window else {
            return
        }
        self.window = window
        self.close = close
        if remembering {
            keyboard.remember(in: window)
        }
        NOpenLayers.open(self, in: window)
        monitor = NSEvent.addLocalMonitorForEvents(
            matching: [.leftMouseDown, .rightMouseDown, .otherMouseDown, .keyDown]
        ) { [weak self] event in
            guard let self else {
                return event
            }
            return self.passes(event) ? event : nil
        }
    }

    func stop() {
        if let monitor {
            NSEvent.removeMonitor(monitor)
        }
        NOpenLayers.close(self)
        monitor = nil
        close = nil
    }

    /// Whether `event` goes on to the app, after closing the popover when it should.
    func passes(_ event: NSEvent) -> Bool {
        guard let window, event.window === window else {
            return true
        }
        if event.type == .keyDown {
            // Escape while an input method composes text only ends that.
            let composing = (window.firstResponder as? NSTextView)?.hasMarkedText() ?? false
            guard event.keyCode == Self.escapeKey, !composing, let close else {
                return true
            }
            close(true)
            return false
        }
        if !holds(event.locationInWindow, in: window) {
            close?(false)
        }
        return true
    }

    /// Whether a point of the window is on the trigger or the panel.
    private func holds(_ point: CGPoint, in window: NSWindow) -> Bool {
        guard let spot = Self.spot(point, in: window) else {
            return true
        }
        return trigger.contains(spot) || panel.contains(spot)
    }

    /// A point of the window (an event's) from the top left of its content, as SwiftUI's global space counts.
    static func spot(_ point: CGPoint, in window: NSWindow) -> CGPoint? {
        guard let content = window.contentView else {
            return nil
        }
        let spot = content.convert(point, from: nil)
        return content.isFlipped ? spot : CGPoint(x: spot.x, y: content.bounds.height - spot.y)
    }
}
