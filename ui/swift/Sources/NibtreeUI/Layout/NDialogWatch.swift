import AppKit

/// What an open dialog hears and remembers: its keys, while no popover, menu or other dialog is over it
/// (Dialog.svelte's `onkeydown` and `strayKeys`), the view that had the keyboard before it (`focusInto`), and where
/// its box is.
@MainActor
final class NDialogWatch: NLayer {
    var options = NDialogKey.Options()
    /// Keeps the app's shortcuts from the views behind it.
    var urgent = false
    var onAction: ((NDialogKey.Action) -> Void)?
    /// Where its layout put what its canvas draws.
    let placed = NDialogPlaced()
    /// The room the dialog is in and its centered box there, for moving it.
    var room = CGSize.zero
    var box = CGRect.zero
    /// Whether the pointer is on a title that moves the dialog.
    var onTitle = false
    private(set) var keyboard = NWindowLayerFocus()
    private weak var window: NSWindow?
    private var cursor: NSCursor?
    /// The dialog that opened last.
    private static weak var newest: NDialogWatch?

    private(set) var isRunning = false
    /// The dialog is on screen, or about to be.
    var isShown = false

    /// Takes the keyboard from the views behind the dialog and listens. Without a window (a picture being drawn) there
    /// is nothing to do.
    func start(in window: NSWindow?, level: Double) {
        stop()
        guard let window else {
            return
        }
        self.window = window
        keyboard = NWindowLayerFocus()
        keyboard.remember(in: window)
        window.makeFirstResponder(nil)
        Self.newest = self
        NLayers.open(self, in: window, level: level)
        isRunning = true
    }

    func stop() {
        isRunning = false
        onAction = nil
        NLayers.close(self)
        onTitle = false
        point(nil)
    }

    /// Gives the keyboard back once SwiftUI took the dialog out of the window. A dialog that opened in its place (the
    /// next question) gives it back instead, when it closes.
    func giveBackSoon() {
        DispatchQueue.main.async {
            MainActor.assumeIsolated {
                if let next = Self.newest, next !== self, next.isRunning {
                    next.keyboard = self.keyboard
                } else {
                    self.keyboard.giveBack()
                }
            }
        }
    }

    /// The pointer's shape over the title; nil for the usual one.
    func point(_ next: NSCursor?) {
        guard next !== cursor else {
            return
        }
        if cursor != nil {
            NSCursor.pop()
        }
        next?.push()
        cursor = next
    }

    /// It covers the window: a press beside its box is on the dim area, which closes it by itself.
    func holds(_ spot: CGPoint) -> Bool { true }

    /// Whether `event` goes on to the app, after the dialog used it.
    func passes(_ event: NSEvent) -> Bool {
        guard event.type == .keyDown, let window, event.window === window, NLayers.isTop(self, in: window) else {
            return true
        }
        let editor = window.firstResponder as? NSTextView
        // Keys that compose text with an input method are the field's.
        if editor?.hasMarkedText() ?? false {
            return true
        }
        let flags = event.modifierFlags
        let (command, control) = (flags.contains(.command), flags.contains(.control))
        let held = NDialogKey.Held(
            command: command || control, other: flags.contains(.option) || flags.contains(.shift))
        var options = options
        // A one-line field types through its window's shared editor; a text area is a text view of its own.
        options.inLineField = editor?.isFieldEditor ?? false
        options.inText = window.firstResponder is NSText
        let key = NDialogKey(code: event.keyCode)
        // A filter with text clears it first.
        if key == .escape, NInputBoxField.typed(in: window)?.usesEscape ?? false {
            return true
        }
        if let action = key?.action(held: held, options: options) {
            onAction?(action)
            return false
        }
        let typed = event.charactersIgnoringModifiers ?? ""
        return !(urgent && NDialogKey.isShortcut(typed: typed, command: command, control: control))
    }
}

extension NDialog {
    /// A question whose main button has the keyboard on the web (`autofocus`): a plain Return runs `onsubmit` while no
    /// text has the keyboard.
    public func submitsOnReturn() -> Self {
        var dialog = self
        dialog.returnSubmits = true
        return dialog
    }
}

/// What a dialog's layout hands its canvas.
final class NDialogPlaced: @unchecked Sendable {
    /// The box's corner, fractions kept.
    var origin = CGPoint.zero
    var places = NDialogPlaces()
}
