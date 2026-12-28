import AppKit

/// What an open crumb popup hears, like CrumbPopup.svelte's key listeners: the window's keys while its field has the
/// keyboard or nothing has it, before the field takes them, and presses outside a floating list.
@MainActor
final class NCrumbPopupWatch: NLayer {
    /// Where the popup is, in its window's content from its top left.
    var panel = CGRect.null
    /// The top left of the room a floating popup is in, and its crumb there.
    var room = CGPoint.zero
    var crumb: CGRect?
    /// Where the bar of the crumb is, if it opened the popup: a press on another crumb does not leave it.
    var bar: NBreadcrumbsSpot?
    /// Whether the popup's field has the keyboard.
    var typing = false
    /// Whether the popup used the key.
    var onKey: ((NSEvent) -> Bool)?
    /// A press outside the popup and its crumb.
    var onLeave: (() -> Void)?
    /// Gives the popup's field the keyboard.
    var takeKeyboard: (() -> Void)?
    let keyboard = NWindowLayerFocus()
    let wait = NFieldWait(dropsLate: true)
    /// The entry the pointer highlighted last, which needs no scrolling into view.
    var pointed: Int?
    /// Where the pointer rested when a key moved the highlight: rows that scroll under it do not take it back.
    var resting: CGPoint?
    /// Escape closed the popup, so the keyboard goes back to the view that had it.
    var escaped = false
    private var help: String?
    private weak var window: NSWindow?

    private(set) var isRunning = false

    /// Without a window (a picture being drawn) there is nothing to watch. With `waits` keys wait for the field.
    func start(in window: NSWindow?, waits: Bool = false) {
        stop()
        guard let window else {
            return
        }
        self.window = window
        keyboard.remember(in: window)
        NLayers.open(self, in: window)
        isRunning = true
        if waits {
            wait.start(selects: false)
        }
    }

    func stop() {
        NLayers.close(self)
        isRunning = false
        wait.stop()
        (onKey, onLeave, takeKeyboard) = (nil, nil, nil)
        typing = false
        show(help: nil)
    }

    /// What types in the popup's field: the window's shared editor of text fields.
    private var editor: NSTextView? {
        (window?.firstResponder as? NSTextView).flatMap { $0.isFieldEditor ? $0 : nil }
    }

    func fieldIsReady() {
        wait.fieldIsReady { [weak self] in self?.editor }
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
            if wait.isRunning {
                if NCrumbKey(event) == .escape {
                    _ = onKey?(event)
                } else {
                    wait.keep(event)
                }
                return false
            }
            // Keys that compose text with an input method are the field's.
            if (window.firstResponder as? NSTextView)?.hasMarkedText() ?? false {
                return true
            }
            let stray = window.firstResponder == nil || window.firstResponder === window
            guard typing || stray, let onKey else {
                return passesToOthers(event)
            }
            return !onKey(event)
        }
        // One that does not float is a part of what is around it.
        if crumb != nil, let spot = NPopoverWatch.spot(event.locationInWindow, in: window), !holds(spot) {
            onLeave?()
        }
        return true
    }

    /// A view under a floating popup has the keyboard, which happens only by mistake: a press there closes it. That
    /// may be a text, so the field takes the keyboard back first.
    private func passesToOthers(_ event: NSEvent) -> Bool {
        guard crumb != nil, let takeKeyboard else {
            return true
        }
        wait.start(selects: false)
        wait.keep(event)
        takeKeyboard()
        return false
    }

    func holds(_ spot: CGPoint) -> Bool {
        panel.contains(spot) || (bar?.rect.contains(spot) ?? false)
            || (crumb?.offsetBy(dx: room.x, dy: room.y).contains(spot) ?? false)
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
