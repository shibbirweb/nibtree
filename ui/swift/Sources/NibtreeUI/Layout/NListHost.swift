import AppKit
import SwiftUI

/// An AppKit view over a list's rows, there only once the list needs one: when it scrolls, has a menu, or was used
/// with the keyboard. SwiftUI on macOS 14 cannot tell where a scroll view stands, scroll to a row that is not drawn,
/// or hear a right click; this view does. Every other event goes through it to the rows.
struct NListHost: NSViewRepresentable {
    let core: NListCore
    /// Whether the scroll view around it is the list's own, whose scrolling it follows.
    var scrolls = false
    /// A right click on the rows: its spot in them, and in the window from the top left.
    var onMenu: (@MainActor (CGPoint, CGPoint) -> Void)?
    /// After the list scrolled or its rows changed height: the part of the rows in view.
    var onSettle: (@MainActor (CGRect) -> Void)?

    func makeNSView(context: Context) -> NListHostView {
        let view = NListHostView()
        update(view)
        return view
    }

    func updateNSView(_ view: NListHostView, context: Context) {
        update(view)
    }

    private func update(_ view: NListHostView) {
        view.core = core
        view.scrolls = scrolls
        view.onMenu = onMenu
        view.onSettle = onSettle
        core.host = view
    }
}

final class NListHostView: NSView {
    var core: NListCore?
    var scrolls = false
    var onMenu: (@MainActor (CGPoint, CGPoint) -> Void)?
    var onSettle: (@MainActor (CGRect) -> Void)?
    private var waiting = false

    override var isFlipped: Bool { true }

    private var clip: NSClipView? { enclosingScrollView?.contentView }

    /// The part of the rows in view, in a scroll view.
    var seen: CGRect? { clip.map { rowsSeen(in: $0) } }

    private func rowsSeen(in clip: NSClipView) -> CGRect { convert(clip.bounds, from: clip) }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        NotificationCenter.default.removeObserver(self)
        guard window != nil else {
            return
        }
        if scrolls, let clip {
            clip.postsBoundsChangedNotifications = true
            clip.postsFrameChangedNotifications = true
            let center = NotificationCenter.default
            center.addObserver(
                self, selector: #selector(clipScrolled), name: NSView.boundsDidChangeNotification, object: clip)
            center.addObserver(
                self, selector: #selector(clipResized), name: NSView.frameDidChangeNotification, object: clip)
        }
        settleSoon()
    }

    override func setFrameSize(_ newSize: NSSize) {
        super.setFrameSize(newSize)
        settleSoon()
    }

    @objc private func clipScrolled() {
        if let clip {
            core?.scrolled(to: rowsSeen(in: clip), total: bounds.height)
        }
        settleSoon()
    }

    @objc private func clipResized() {
        settleSoon()
    }

    /// On the next turn of the main queue, once for all the changes of this one: SwiftUI may be laying out now.
    private func settleSoon() {
        guard !waiting else {
            return
        }
        waiting = true
        DispatchQueue.main.async { [weak self] in
            MainActor.assumeIsolated { self?.settle() }
        }
    }

    private func settle() {
        waiting = false
        guard window != nil else {
            return
        }
        if scrolls {
            core?.settle()
        }
        core?.showPending()
        if let clip {
            onSettle?(rowsSeen(in: clip))
        }
    }

    /// Scrolls the nearest scroll view (the list's own, or the one the list sits in) to a box of the rows.
    func show(top: CGFloat, bottom: CGFloat, place: NRevealPlace, onlyHidden: Bool = false) {
        guard
            let box = seen,
            let target = NRowSpans.scroll(
                toShow: top, bottom, from: box.minY, height: box.height, place: place, onlyHidden: onlyHidden)
        else {
            return
        }
        scroll(to: target)
    }

    /// Scrolls that scroll view so the view starts `top` points down the rows, or as near as they go.
    func scroll(to top: CGFloat) {
        guard let clip, let scroll = enclosingScrollView, let box = seen else {
            return
        }
        var room = clip.bounds
        room.origin = convert(CGRect(x: box.minX, y: top, width: box.width, height: box.height), to: clip).origin
        clip.scroll(to: clip.constrainBoundsRect(room).origin)
        scroll.reflectScrolledClipView(clip)
    }

    /// Takes right clicks (and Ctrl clicks) only, when the list has a menu; the rows get everything else.
    override func hitTest(_ point: NSPoint) -> NSView? {
        guard onMenu != nil, let event = NSApp.currentEvent else {
            return nil
        }
        let controlClick = event.type == .leftMouseDown && event.modifierFlags.contains(.control)
        guard event.type == .rightMouseDown || controlClick else {
            return nil
        }
        return super.hitTest(point)
    }

    override func rightMouseDown(with event: NSEvent) {
        openMenu(event)
    }

    override func mouseDown(with event: NSEvent) {
        openMenu(event)
    }

    private func openMenu(_ event: NSEvent) {
        let spot = convert(event.locationInWindow, from: nil)
        onMenu?(spot, inWindow(spot))
    }

    /// A spot in the rows as a spot in the window's content, from its top left.
    func inWindow(_ spot: CGPoint) -> CGPoint {
        let point = convert(spot, to: nil)
        guard let content = window?.contentView else {
            return point
        }
        let inside = content.convert(point, from: nil)
        return content.isFlipped ? inside : CGPoint(x: inside.x, y: content.bounds.height - inside.y)
    }
}
