import AppKit
import SwiftUI

/// What the app hears from a rich editor's page.
struct NRichEditorHostHandlers {
    var onclick: ((NSEvent) -> Void)?
    var onauxclick: ((NSEvent) -> Void)?
    var onkeydown: ((NSEvent) -> Bool)?
    var onscroll: ((CGFloat) -> Void)?

    /// Whether the app hears the mouse or the keyboard, which any page has; only one that scrolls has the rest.
    var isHeard: Bool { onclick != nil || onauxclick != nil || onkeydown != nil }
}

/// The page's handlers of its last body, for the views that hear for it.
@MainActor
final class NRichEditorHostCore {
    var handlers = NRichEditorHostHandlers()
    weak var control: NRichEditorHostControl?
    private var asked: TimeInterval?

    /// Hands the app a key; true when the app used it. A key can come by AppKit and by SwiftUI: it is asked once.
    func key(_ event: NSEvent) -> Bool {
        guard let onkeydown = handlers.onkeydown, asked != event.timestamp else {
            return false
        }
        asked = event.timestamp
        return onkeydown(event)
    }
}

/// The keys a SwiftUI document in the page does not use itself.
struct NRichEditorHostKeys: ViewModifier {
    let core: NRichEditorHostCore
    let hears: Bool

    func body(content: Content) -> some View {
        if hears {
            content.onKeyPress(phases: [.down, .repeat]) { _ in
                guard let event = NSApp.currentEvent, event.type == .keyDown else {
                    return .ignored
                }
                return core.key(event) ? .handled : .ignored
            }
        } else {
            content
        }
    }
}

/// An AppKit view over the page, there when the app listens or the page is a tab stop: SwiftUI on macOS 14 cannot tell
/// how far a page is scrolled, and an AppKit editor's clicks and keys never reach SwiftUI.
struct NRichEditorHostProbe: NSViewRepresentable {
    let core: NRichEditorHostCore
    let isTabStop: Bool
    let scrolls: Bool

    func makeNSView(context: Context) -> NRichEditorHostView {
        let view = NRichEditorHostView(frame: .zero)
        view.focusRingType = .none
        update(view)
        return view
    }

    func updateNSView(_ view: NRichEditorHostView, context: Context) {
        update(view)
    }

    private func update(_ view: NRichEditorHostView) {
        view.core = core
        view.isTabStop = isTabStop
        view.scrolls = scrolls
        core.control?.view = view
    }

    static func dismantleNSView(_ view: NRichEditorHostView, coordinator: ()) {
        view.stop()
    }
}

final class NRichEditorHostView: NSView {
    /// A press that moved further selected text or dragged; it is no click.
    private static let slack: CGFloat = 3
    private static let middleButton = 2
    /// How long a smooth scroll takes, in seconds.
    private static let glide = 0.3

    var core: NRichEditorHostCore?
    var isTabStop = false
    /// Whether the scroll view around it is the page's own.
    var scrolls = false
    private var monitor: Any?
    private var pressed: NSEvent?
    /// The dialog or popover the page itself is in, if any; one that opens later is over the page.
    private weak var under: AnyObject?
    private var top: CGFloat = 0
    private var waiting = false

    override var isFlipped: Bool { true }
    override var acceptsFirstResponder: Bool { true }
    override var canBecomeKeyView: Bool { isTabStop && super.canBecomeKeyView }

    /// The pointer is the document's.
    override func hitTest(_ point: NSPoint) -> NSView? { nil }

    private var clip: NSClipView? { scrolls ? enclosingScrollView?.contentView : nil }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        stop()
        guard let window else {
            return
        }
        under = NOpenLayers.top(in: window)
        monitor = NSEvent.addLocalMonitorForEvents(
            matching: [.leftMouseDown, .leftMouseUp, .otherMouseUp, .keyDown]
        ) { [weak self] event in
            guard let self else {
                return event
            }
            return self.passes(event) ? event : nil
        }
        if let clip {
            clip.postsBoundsChangedNotifications = true
            NotificationCenter.default.addObserver(
                self, selector: #selector(clipMoved), name: NSView.boundsDidChangeNotification, object: clip)
        }
        top = clip.map { convert($0.bounds, from: $0).minY } ?? 0
        core?.control?.top = top
        // What the app asked for before the page was there; it is laid out by the next turn.
        DispatchQueue.main.async { [weak self] in
            MainActor.assumeIsolated { self?.core?.control?.settle() }
        }
    }

    func stop() {
        if let monitor {
            NSEvent.removeMonitor(monitor)
        }
        monitor = nil
        pressed = nil
        NotificationCenter.default.removeObserver(self)
    }

    // MARK: Scrolling

    /// Told once per turn of the main queue, like a web page's scroll event per frame.
    @objc private func clipMoved() {
        guard let clip else {
            return
        }
        let now = convert(clip.bounds, from: clip).minY
        guard now != top else {
            return
        }
        top = now
        core?.control?.top = now
        guard !waiting else {
            return
        }
        waiting = true
        DispatchQueue.main.async { [weak self] in
            MainActor.assumeIsolated { self?.tellScroll() }
        }
    }

    private func tellScroll() {
        waiting = false
        core?.handlers.onscroll?(top)
    }

    var room: (page: CGFloat, seen: CGFloat)? {
        clip.map { (page: bounds.height, seen: convert($0.bounds, from: $0).height) }
    }

    func scroll(to top: CGFloat, smooth: Bool) {
        guard let clip, let scroll = enclosingScrollView else {
            return
        }
        let seen = convert(clip.bounds, from: clip)
        var room = clip.bounds
        room.origin = convert(CGRect(x: seen.minX, y: top, width: seen.width, height: seen.height), to: clip).origin
        let target = clip.constrainBoundsRect(room).origin
        guard smooth, !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion else {
            clip.scroll(to: target)
            scroll.reflectScrolledClipView(clip)
            return
        }
        NSAnimationContext.runAnimationGroup { context in
            context.duration = Self.glide
            clip.animator().setBoundsOrigin(target)
        } completionHandler: {
            MainActor.assumeIsolated { scroll.reflectScrolledClipView(clip) }
        }
    }

    // MARK: Clicks and keys

    /// Whether `event` goes on to the app: all do but a key the app used.
    func passes(_ event: NSEvent) -> Bool {
        guard let window, event.window === window else {
            return true
        }
        switch event.type {
        case .leftMouseDown:
            pressed = nil
            if core?.handlers.onclick != nil, holds(event.locationInWindow) {
                pressed = event
                followPress()
            }
        case .leftMouseUp:
            lift(at: event.locationInWindow)
        case .otherMouseUp:
            if event.buttonNumber == Self.middleButton, holds(event.locationInWindow) {
                core?.handlers.onauxclick?(event)
            }
        case .keyDown:
            return !(hasKeyboard && core?.key(event) ?? false)
        default:
            break
        }
        return true
    }

    /// A text view follows the pointer in a loop of its own until the button is up, and no monitor hears that. The run
    /// loop is back in its default mode only after it.
    private func followPress() {
        RunLoop.main.perform(inModes: [.default]) { [weak self] in
            MainActor.assumeIsolated {
                if let self, let window = self.window, NSEvent.pressedMouseButtons & 1 == 0 {
                    self.lift(at: window.mouseLocationOutsideOfEventStream)
                }
            }
        }
    }

    private func lift(at spot: CGPoint) {
        guard let press = pressed else {
            return
        }
        pressed = nil
        let start = press.locationInWindow
        if abs(spot.x - start.x) <= Self.slack, abs(spot.y - start.y) <= Self.slack {
            core?.handlers.onclick?(press)
        }
    }

    /// Whether a spot in the window is on the part of the page in view, with nothing opened over it.
    private func holds(_ spot: CGPoint) -> Bool {
        guard let window, NOpenLayers.top(in: window) === under else {
            return false
        }
        if let clip {
            return clip.bounds.contains(clip.convert(spot, from: nil))
        }
        return bounds.contains(convert(spot, from: nil))
    }

    /// Whether the page, or an AppKit view in it, has the keyboard and is not composing text with it.
    private var hasKeyboard: Bool {
        guard let responder = window?.firstResponder as? NSView else {
            return false
        }
        if (responder as? NSTextView)?.hasMarkedText() ?? false {
            return false
        }
        return responder === self || clip.map { responder.isDescendant(of: $0) } ?? false
    }
}
