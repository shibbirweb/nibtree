import AppKit

/// The wheel with Ctrl or Cmd, and a pinch, over a live code editor (`src/lib/editor/wheelZoom.ts`).
extension NCodeEditorText {
    override func scrollWheel(with event: NSEvent) {
        if !zoom(with: event) {
            super.scrollWheel(with: event)
        }
    }

    override func magnify(with event: NSEvent) {
        guard let onzoom else {
            super.magnify(with: event)
            return
        }
        // A web view gets a pinch as a wheel with Ctrl, 100 for the double size.
        onzoom(-100 * Double(event.magnification), false)
    }

    /// True when it was for the size of the text.
    func zoom(with event: NSEvent) -> Bool {
        guard let onzoom, !event.modifierFlags.isDisjoint(with: [.control, .command]) else {
            return false
        }
        // The web counts the other way round: down is more.
        onzoom(-Double(event.scrollingDeltaY), !event.hasPreciseScrollingDeltas)
        return true
    }
}

extension NCodeEditorNumbers {
    override func scrollWheel(with event: NSEvent) {
        if !text.zoom(with: event) {
            // On the web the numbers are inside what scrolls.
            text.enclosingScrollView?.scrollWheel(with: event)
        }
    }

    override func magnify(with event: NSEvent) {
        text.magnify(with: event)
    }
}
