#if DEBUG
import AppKit
import NibtreeKit
import NibtreeUI

extension TestTools {
    /// A press of the mouse; `end` is where a drag goes.
    struct Press: Sendable {
        let start: CGPoint
        let end: CGPoint?
        let clicks: Int
        let isRight: Bool
        let held: NSEvent.ModifierFlags

        /// Where the mouse is, step by step.
        var steps: [(kind: NSEvent.EventType, point: CGPoint)] {
            let (down, up): (NSEvent.EventType, NSEvent.EventType) =
                isRight ? (.rightMouseDown, .rightMouseUp) : (.leftMouseDown, .leftMouseUp)
            guard let end else {
                return [(down, start), (up, start)]
            }
            let moves = (1...4).map { step -> (kind: NSEvent.EventType, point: CGPoint) in
                let part = CGFloat(step) / 4
                let point = CGPoint(
                    x: start.x + (end.x - start.x) * part, y: start.y + (end.y - start.y) * part)
                return (isRight ? .rightMouseDragged : .leftMouseDragged, point)
            }
            return [(down, start)] + moves + [(up, end)]
        }
    }

    /// SwiftUI has a view of its own for what scrolls, from which macOS keeps the click in a window behind others. This
    /// lets its class take it while the app is tried.
    @MainActor
    private static func acceptFirstMouse(in view: NSView) {
        guard Presence.isInBackground, !(view is NSText || view is NSControl), !view.acceptsFirstMouse(for: nil) else {
            return
        }
        let selector = #selector(NSView.acceptsFirstMouse(for:))
        let accepts: @convention(block) (AnyObject, AnyObject?) -> Bool = { _, _ in true }
        class_replaceMethod(type(of: view), selector, imp_implementationWithBlock(accepts), "c@:@")
    }

    @MainActor
    static func click(_ press: Press, in window: MainWindow, then next: () throws -> Void) async throws {
        guard let content = window.contentView, content.bounds.contains(press.start) else {
            throw McpToolError("That point is not in the window")
        }
        let place = { (point: CGPoint) in NSPoint(x: point.x, y: content.bounds.height - point.y) }
        for count in 1...press.clicks {
            let steps = press.steps
            let events = steps.compactMap { step in
                NSEvent.mouseEvent(
                    with: step.kind, location: place(step.point), modifierFlags: press.held,
                    timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: window.windowNumber,
                    context: nil, eventNumber: 0, clickCount: count, pressure: 0)
            }
            guard events.count == steps.count else {
                throw McpToolError("No event for a click")
            }
            let start = place(press.start)
            guard let hit = content.hitTest(content.superview?.convert(start, from: nil) ?? start) else {
                throw McpToolError("Nothing takes a click there")
            }
            Self.hit = "\(type(of: hit))"
            acceptFirstMouse(in: hit)
            events.forEach { post($0) }
            if count == press.clicks {
                try next()
            }
            let isCovered = window.isDialogOpen || window.chrome.contextMenu != nil || window.openMenu != nil
            if hit is NSText || hit is NSControl, !press.isRight, !isCovered {
                // It takes no first click in a window behind others, so it gets this one itself. It follows the mouse
                // and takes the rest from the queue.
                NSApplication.shared.discardEvents(matching: .leftMouseDown, before: nil)
                hit.mouseDown(with: events[0])
            }
            try await Task.sleep(for: .milliseconds(50))
        }
    }
}
#endif
