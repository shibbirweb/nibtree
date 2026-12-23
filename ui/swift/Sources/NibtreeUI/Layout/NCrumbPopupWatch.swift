import AppKit

/// What an open crumb popup hears, like CrumbPopup.svelte's key listeners: the window's keys while its field has the
/// keyboard or nothing has it, before the field takes them, and presses outside a floating list.
@MainActor
final class NCrumbPopupWatch {
    /// Where the popup is, in its window's content from its top left.
    var panel = CGRect.null
    /// The top left of the room a floating popup is in, and its crumb there.
    var room = CGPoint.zero
    var crumb: CGRect?
    /// Whether the popup's field has the keyboard.
    var typing = false
    /// Whether the popup used the key.
    var onKey: ((NSEvent) -> Bool)?
    /// A press outside the popup and its crumb.
    var onLeave: (() -> Void)?
    let keyboard = NWindowLayerFocus()
    /// The entry the pointer highlighted last, which needs no scrolling into view.
    var pointed: Int?
    /// Where the pointer rested when a key moved the highlight: rows that scroll under it do not take it back.
    var resting: CGPoint?
    /// Escape closed the popup, so the keyboard goes back to the view that had it.
    var escaped = false
    private var help: String?
    private weak var window: NSWindow?
    private var monitor: Any?

    var isRunning: Bool { monitor != nil }

    /// Without a window (a picture being drawn) there is nothing to watch.
    func start(in window: NSWindow?) {
        stop()
        guard let window else {
            return
        }
        self.window = window
        keyboard.remember(in: window)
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
        onKey = nil
        onLeave = nil
        show(help: nil)
    }

    /// The tooltip of the row under the pointer, or none.
    func show(help next: String?) {
        guard next != help else {
            return
        }
        if let help {
            NHoverHelpHost.hide(help)
        }
        if let next {
            NHoverHelpHost.show(next)
        }
        help = next
    }

    /// Whether `event` goes on to the app, after the popup used it.
    func passes(_ event: NSEvent) -> Bool {
        guard let window, event.window === window else {
            return true
        }
        if event.type == .keyDown {
            // Keys that compose text with an input method are the field's.
            if (window.firstResponder as? NSTextView)?.hasMarkedText() ?? false {
                return true
            }
            let stray = window.firstResponder == nil || window.firstResponder === window
            guard typing || stray, let onKey else {
                return true
            }
            return !onKey(event)
        }
        guard let crumb, let spot = NPopoverWatch.spot(event.locationInWindow, in: window) else {
            return true
        }
        if !panel.contains(spot), !crumb.offsetBy(dx: room.x, dy: room.y).contains(spot) {
            onLeave?()
        }
        return true
    }
}

extension NCrumbKey {
    /// Virtual key codes, the same on every keyboard layout.
    private static let codes: [UInt16: NCrumbKey] = [
        126: .up, 125: .down, 116: .pageUp, 121: .pageDown, 115: .home, 119: .end, 36: .enter, 76: .enter,
        53: .escape, 48: .tab,
    ]

    /// Nil for a key the list does not use. Ctrl+N and Ctrl+P are Down and Up; Home and End count only alone.
    @MainActor
    init?(_ event: NSEvent) {
        let held = event.modifierFlags.intersection([.command, .control, .option, .shift])
        if held == .control, let letter = event.charactersIgnoringModifiers, letter == "n" || letter == "p" {
            self = letter == "n" ? .down : .up
            return
        }
        guard let key = Self.codes[event.keyCode], held.isEmpty || (key != .home && key != .end) else {
            return nil
        }
        self = key
    }
}
