import AppKit

/// What an open command palette hears: the window's keys while its field has the keyboard or nothing has it, before
/// the field takes them, and while no menu, popover or dialog is over it.
@MainActor
final class NCommandPaletteWatch: NLayer {
    /// Whether the palette's field has the keyboard.
    var typing = false
    /// Whether the palette used the key.
    var onKey: ((NSEvent) -> Bool)?
    let keyboard = NWindowLayerFocus()
    /// The highlight for the items on show.
    var highlight = NPaletteHighlight()
    /// Where the popup's parts were laid out.
    let placed = NCommandPalettePlaced()
    /// The item the pointer highlighted last, which needs no scrolling into view.
    var pointed: Int?
    /// Where the pointer rested when a key moved the highlight: rows that scroll under it do not take it back.
    var resting: CGPoint?
    /// Escape or a click outside closed the palette, so the keyboard goes back to the view that had it.
    var dismissed = false
    private weak var window: NSWindow?

    private(set) var isRunning = false

    /// Without a window (a picture being drawn) there is nothing to watch.
    func start(in window: NSWindow?) {
        stop()
        guard let window else {
            return
        }
        self.window = window
        keyboard.remember(in: window)
        NLayers.open(self, in: window)
        isRunning = true
    }

    func stop() {
        NLayers.close(self)
        isRunning = false
        onKey = nil
        typing = false
    }

    /// It covers the window: its backdrop closes it by itself.
    func holds(_ spot: CGPoint) -> Bool { true }

    /// Whether `event` goes on to the app, after the palette used it.
    func passes(_ event: NSEvent) -> Bool {
        guard event.type == .keyDown, let window, event.window === window, NLayers.isTop(self, in: window) else {
            return true
        }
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
}

/// The web `CommandPalette`'s `step()` and `highlighted()`: keep one next to the palette's state and hand it to
/// `NCommandPalette.control(_:)`.
@MainActor
public final class NCommandPaletteControl {
    var move: ((Int) -> Void)?
    var read: (() -> NPaletteItem?)?

    public init() {}

    /// Moves the highlight by `step` rows, such as when the key that opened the palette is pressed again.
    public func step(by step: Int) {
        move?(step)
    }

    /// The highlighted item, for a key that acts on it, such as one that removes it.
    public func highlighted() -> NPaletteItem? {
        read?()
    }
}
