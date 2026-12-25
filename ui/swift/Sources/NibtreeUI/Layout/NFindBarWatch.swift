import AppKit

/// What a find bar hears while one of its fields has the keyboard: the window's keys, before the field takes them, and
/// while no menu, popover or dialog opened over it.
@MainActor
final class NFindBarWatch {
    /// Whether the bar used the key.
    var onKey: ((NSEvent, NFindField) -> Bool)?
    /// Whether the field that gets the keyboard next has its text selected.
    var selects = false
    private(set) var field: NFindField?
    private weak var window: NSWindow?
    /// The dialog or popover the bar is in, if any.
    private weak var under: AnyObject?
    private var monitor: Any?

    /// Without a window (a picture being drawn) there is nothing to watch.
    func start(_ field: NFindField, in window: NSWindow?) {
        stop()
        guard let window else {
            return
        }
        self.field = field
        self.window = window
        under = NOpenLayers.top(in: window)
        monitor = NSEvent.addLocalMonitorForEvents(matching: [.keyDown]) { [weak self] event in
            guard let self else {
                return event
            }
            return self.passes(event) ? event : nil
        }
    }

    /// Stops when `field` is still the one it watches: the other field may have taken over.
    func stop(_ field: NFindField) {
        if field == self.field {
            stop()
        }
    }

    func stop() {
        if let monitor {
            NSEvent.removeMonitor(monitor)
        }
        monitor = nil
        field = nil
    }

    /// Whether `event` goes on to the field, after the bar used it.
    func passes(_ event: NSEvent) -> Bool {
        guard let field, let window, event.window === window, NOpenLayers.top(in: window) === under else {
            return true
        }
        return !(onKey?(event, field) ?? false)
    }

    /// Whether the field is composing text with an input method, whose Return and Escape are its own.
    static func isComposing(_ event: NSEvent) -> Bool {
        (event.window?.firstResponder as? NSTextView)?.hasMarkedText() ?? false
    }

    /// The text of the field with the keyboard selected, or the caret at its end. AppKit selects a field's whole text
    /// when it takes the focus.
    static func putCaret(selecting: Bool) {
        guard let editor = NSApp.keyWindow?.firstResponder as? NSTextView else {
            return
        }
        if selecting {
            editor.selectAll(nil)
        } else {
            editor.moveToEndOfDocument(nil)
        }
    }
}

/// The web `FindBar`'s `focus()`: keep one next to the bar's state and hand it to `NFindBar.control(_:)`.
@MainActor
public final class NFindBarControl {
    private var put: ((NFindField, Bool) -> Void)?
    private var waiting: (field: NFindField, select: Bool)?

    public init() {}

    /// Puts the keyboard in a field, its text selected when `select`. Called just before the bar shows, it waits for
    /// the bar.
    public func focus(_ field: NFindField, select: Bool) {
        if let put {
            put(field, select)
        } else {
            waiting = (field, select)
        }
    }

    func attach(_ put: @escaping (NFindField, Bool) -> Void) {
        self.put = put
        if let waiting {
            self.waiting = nil
            put(waiting.field, waiting.select)
        }
    }

    func detach() {
        put = nil
    }
}
