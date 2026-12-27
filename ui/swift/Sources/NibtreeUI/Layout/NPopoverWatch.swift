import AppKit

/// Closes an open popover on Escape and on a press outside it and its trigger, like Popover.svelte's window listeners:
/// `NLayers` gives it the app's events while the panel shows. A press goes on to what it hit; Escape does not.
@MainActor
final class NPopoverWatch: NLayer {
    /// Where the trigger and the panel are, in their window's content from its top left.
    var trigger = CGRect.null
    var panel = CGRect.null
    let keyboard = NWindowLayerFocus()
    /// The panel is on screen, or about to be.
    var isShown = false
    private weak var window: NSWindow?
    /// Closes the popover, told whether Escape did it.
    private var close: ((_ byEscape: Bool) -> Void)?

    private static let escapeKey: UInt16 = 53

    /// The window a palette opens in: the one with the keyboard, or at launch, before any has it, one on screen. An app
    /// behind others has no `keyWindow`, though one of its windows may count itself as that.
    static var currentWindow: NSWindow? {
        let windows = NSApp?.windows ?? []
        return NSApp?.keyWindow ?? windows.first { $0.isKeyWindow } ?? windows.first { $0.isVisible }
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
        NLayers.open(self, in: window)
    }

    func stop() {
        NLayers.close(self)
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
            let isFieldKey = NInputBoxField.typed(in: window)?.usesEscape ?? false
            guard event.keyCode == Self.escapeKey, !composing, !isFieldKey, let close else {
                return true
            }
            close(true)
            return false
        }
        if let spot = Self.spot(event.locationInWindow, in: window), !holds(spot) {
            close?(false)
        }
        return true
    }

    /// Whether what has the keyboard is in the panel.
    var holdsKeyboard: Bool {
        guard let window, let holder = window.firstResponder as? NSView, holder !== window.contentView else {
            return false
        }
        let middle = holder.convert(CGPoint(x: holder.bounds.midX, y: holder.bounds.midY), to: nil)
        return Self.spot(middle, in: window).map { panel.contains($0) } ?? false
    }

    func holds(_ spot: CGPoint) -> Bool {
        trigger.contains(spot) || panel.contains(spot)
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
