import AppKit
import NibtreeTokens

/// A completion list that scrolls: over a code editor, or in SwiftUI when its rows do not fit. It never takes the
/// keyboard, and a press in it does not take that from the editor.
final class NCompletionListView: NSView {
    var onselect: ((Int) -> Void)?

    private(set) var look = NCompletionListLook([])
    private(set) var selected = 0
    private var palette = Palette.light
    private(set) var top: CGFloat = 0

    override var isFlipped: Bool { true }
    override var acceptsFirstResponder: Bool { false }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    /// Another list starts at its top; the same one stays where it was.
    func show(_ next: NCompletionListLook, selected: Int, palette: Palette) {
        if next.items != look.items {
            top = 0
        }
        look = next
        self.selected = selected
        self.palette = palette
        top = next.top(showing: selected, from: top)
        needsDisplay = true
        setAccessibilityRole(.list)
        setAccessibilityValue(next.items.indices.contains(selected) ? next.items[selected].label : "")
    }

    override func draw(_ dirtyRect: NSRect) {
        if let cg = NSGraphicsContext.current?.cgContext {
            look.draw(
                selected: selected, top: top, palette: palette, scale: window?.backingScaleFactor ?? 2, in: cg)
        }
    }

    // MARK: The pointer

    /// What lies beside the box, under its shadow, still gets its clicks.
    override func hitTest(_ point: NSPoint) -> NSView? {
        let point = convert(point, from: superview)
        return bounds.insetBy(dx: NPopupBox.reach, dy: NPopupBox.reach).contains(point) ? self : nil
    }

    override func mouseDown(with event: NSEvent) {
        if let row = look.row(at: convert(event.locationInWindow, from: nil), top: top) {
            onselect?(row)
        }
    }

    override func scrollWheel(with event: NSEvent) {
        let step = event.hasPreciseScrollingDeltas ? 1 : NCompletionListLook.rowHeight
        let next = min(look.mostTop, max(0, top - event.scrollingDeltaY * step))
        if next != top {
            top = next
            needsDisplay = true
        }
    }

    override func resetCursorRects() {
        addCursorRect(bounds.insetBy(dx: NPopupBox.reach, dy: NPopupBox.reach), cursor: .pointingHand)
    }
}
