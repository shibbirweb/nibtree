import AppKit

/// What had the keyboard before a layer opened (WindowLayer.svelte's `returnFocus`), to give it back when the layer
/// goes: the one way for window layers, dialogs, popovers and palettes. A menu never takes the keyboard.
@MainActor
final class NWindowLayerFocus {
    private weak var window: NSWindow?
    private weak var view: NSView?
    /// What was selected in a text field; other views keep that themselves.
    private var selection: NSRange?

    /// Remembers the view with the keyboard in `window`. A text field types through its window's shared editor, which
    /// leaves with the focus: the field is what is remembered.
    func remember(in window: NSWindow?) {
        self.window = window
        let holder = window?.firstResponder
        if let editor = holder as? NSTextView, editor.isFieldEditor {
            view = editor.delegate as? NSView
            selection = editor.selectedRange()
        } else {
            view = holder as? NSView
            selection = nil
        }
    }

    /// Gives the keyboard back, if the view is still in its window.
    func giveBack() {
        guard let window, let view, view.window === window else {
            return
        }
        window.makeFirstResponder(view)
        if let selection, let editor = (view as? NSTextField)?.currentEditor() {
            let length = (editor.string as NSString).length
            let start = min(selection.location, length)
            editor.selectedRange = NSRange(location: start, length: min(selection.length, length - start))
        }
    }

    /// Gives it back on the next turn of the main queue: SwiftUI is still taking the layer out of the window now, and
    /// drops the focus with it.
    func giveBackSoon() {
        DispatchQueue.main.async {
            MainActor.assumeIsolated { self.giveBack() }
        }
    }
}
