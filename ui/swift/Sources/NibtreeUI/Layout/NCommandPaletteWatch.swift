import AppKit
import SwiftUI

/// What an open command palette hears: the window's keys while its field has the keyboard or nothing has it, before
/// the field takes them, and while no menu, popover or dialog is over it.
@MainActor
final class NCommandPaletteWatch: NLayer {
    /// Whether the palette's field has the keyboard.
    var typing = false
    /// Whether the palette used the key.
    var onKey: ((NSEvent) -> Bool)?
    /// Whether the caller used a key of a field of its own, such as the Replace field: the palette's keys are not there.
    var onOtherKey: ((NSEvent) -> Bool)?
    /// Gives the palette's field the keyboard.
    var takeKeyboard: (() -> Void)?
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
    private(set) weak var window: NSWindow?

    private(set) var isRunning = false
    private var waiting: (selects: Bool, keys: [NSEvent])?
    /// Counts the waits, as a palette may open again while the time of the last one still runs.
    private(set) var waits = 0
    /// Puts a key into the app's queue; a test has one of its own.
    var post: (_ key: NSEvent, _ atStart: Bool) -> Void = { NSApplication.shared.postEvent($0, atStart: $1) }

    /// Without a window (a picture being drawn) there is nothing to watch.
    /// `selects` is whether the text in the field is, once that has the keyboard; nil waits for no field.
    func start(in window: NSWindow?, selects: Bool? = nil) {
        stop()
        guard let window else {
            return
        }
        self.window = window
        keyboard.remember(in: window)
        NLayers.open(self, in: window)
        isRunning = true
        if let selects {
            waitForField(selects: selects)
        }
    }

    func stop() {
        NLayers.close(self)
        isRunning = false
        waiting = nil
        (onKey, onOtherKey, takeKeyboard) = (nil, nil, nil)
        typing = false
    }

    /// What types in the palette's field: the window's shared editor of text fields.
    var editor: NSTextView? {
        // The view that had the keyboard before may be a text too, such as a code editor.
        (window?.firstResponder as? NSTextView).flatMap { $0.isFieldEditor ? $0 : nil }
    }

    /// The field comes and gets the keyboard in one of the next turns. Until then keys wait here: they must not go to
    /// the view that had it before, which may be a text.
    private func waitForField(selects: Bool) {
        waiting = (selects, [])
        waits += 1
        // Without the keyboard, whatever the reason, the keys go on.
        DispatchQueue.main.asyncAfter(deadline: .now() + 1) { [weak self, waits = self.waits] in
            self?.endWaiting(waits)
        }
    }

    /// The field has the keyboard. AppKit selects a field's whole text then; the caret goes to the end instead, so that
    /// typing goes on after a prefix such as ">", unless the palette `selects` its text.
    func fieldIsReady() {
        // AppKit selects it after it told so.
        DispatchQueue.main.async { [weak self, waits = self.waits] in
            guard let self, waits == self.waits, let (selects, _) = waiting else {
                return
            }
            if selects {
                editor?.selectAll(nil)
            } else {
                editor?.moveToEndOfDocument(nil)
            }
            endWaiting(waits)
        }
    }

    /// Ends one wait, not a later one. The keys go before those that came to the app's queue meanwhile.
    func endWaiting(_ wait: Int) {
        guard wait == waits, let keys = waiting?.keys else {
            return
        }
        waiting = nil
        keys.reversed().forEach { post($0, true) }
    }

    /// Closes the palette for whoever left it. The keyboard goes back once it is out of the window.
    func dismiss(_ open: Binding<Bool>, then onclose: (() -> Void)?) {
        guard open.wrappedValue, !dismissed else {
            return
        }
        dismissed = true
        open.wrappedValue = false
        onclose?()
    }

    /// It covers the window: its backdrop closes it by itself.
    func holds(_ spot: CGPoint) -> Bool { true }

    /// Whether `event` goes on to the app, after the palette used it.
    func passes(_ event: NSEvent) -> Bool {
        guard event.type == .keyDown, let window, event.window === window, NLayers.isTop(self, in: window) else {
            return true
        }
        if waiting != nil {
            if NCrumbKey(event) == .escape {
                _ = onKey?(event)
            } else {
                waiting?.keys.append(event)
            }
            return false
        }
        // Keys that compose text with an input method are the field's.
        if (window.firstResponder as? NSTextView)?.hasMarkedText() ?? false {
            return true
        }
        if !typing, editor != nil {
            return !(onOtherKey?(event) ?? false)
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
    var end: (() -> Void)?
    var editor: (() -> NSTextView?)?
    var take: (() -> Void)?

    public init() {}

    /// Gives the palette's field the keyboard, such as when a field of the caller goes away.
    public func focusField() {
        take?()
    }

    /// Moves the highlight by `step` rows, such as when the key that opened the palette is pressed again.
    public func step(by step: Int) {
        move?(step)
    }

    /// The highlighted item, for a key that acts on it, such as one that removes it.
    public func highlighted() -> NPaletteItem? {
        read?()
    }

    /// Closes the palette as Escape does: the keyboard goes back to the view that had it.
    public func dismiss() {
        end?()
    }

    /// Nothing is selected in the field and the caret is behind the last letter, so Delete has nothing to take there.
    public var isCaretAtEnd: Bool {
        guard let editor = editor?() else {
            return true
        }
        return editor.selectedRange() == NSRange(location: (editor.string as NSString).length, length: 0)
    }
}
