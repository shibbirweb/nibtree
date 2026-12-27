import AppKit
import NibtreeKit

/// Hears two taps of Shift in a window, wherever the keyboard is in it. It only looks at the keys that the app gets
/// itself, and takes none of them away.
@MainActor
final class ShiftListener {
    private var detector = DoubleShift()
    private var monitor: Any?

    init(in window: NSWindow, onDoubleShift: @escaping @MainActor () -> Void) {
        monitor = NSEvent.addLocalMonitorForEvents(
            matching: [.flagsChanged, .keyDown, .leftMouseDown, .rightMouseDown, .otherMouseDown]
        ) { [weak self, weak window] event in
            if let self, let window, event.window === window, hear(event, in: window) {
                // The key goes its way first.
                DispatchQueue.main.async { onDoubleShift() }
            }
            return event
        }
    }

    private func hear(_ event: NSEvent, in window: NSWindow) -> Bool {
        guard event.type == .flagsChanged else {
            detector.spoil()
            return false
        }
        let held = event.modifierFlags
        return detector.changed(
            key: event.keyCode, isShiftDown: held.contains(.shift),
            isOtherHeld: !held.isDisjoint(with: [.command, .control, .option]),
            isComposing: (window.firstResponder as? NSTextView)?.hasMarkedText() ?? false, at: event.timestamp)
    }

    /// The window lost the keyboard.
    func reset() {
        detector.reset()
    }

    func stop() {
        if let monitor {
            NSEvent.removeMonitor(monitor)
        }
        monitor = nil
    }
}
