import AppKit
import Observation
import SwiftUI

/// Where the dragged tab is. Only the tab under the pointer reads it, so a move does not draw the strip again.
@MainActor
@Observable
final class NTabStripPointer {
    var corner = CGPoint.zero
}

/// What a tab strip keeps between its bodies without redrawing for it: where its tabs are, how far it is scrolled,
/// the events it hears while the pointer is over it, the drag's scrolling and the pointer's shape. The strip scrolls
/// itself, with no scroll view: that is an AppKit view and costs many times the tabs.
final class NTabStripCore: @unchecked Sendable {
    /// The tabs' ids and boxes in the scrolled content, as last placed.
    private(set) var ids: [String] = []
    private(set) var boxes: [CGRect] = []
    /// The strip's width and its content's.
    private(set) var width: CGFloat = 0
    private(set) var content: CGFloat = 0
    /// How far the content is scrolled to the left.
    private(set) var offset: CGFloat = 0
    /// The active tab last brought into view; nil before the first time.
    private var revealed: String??

    /// Where the pointer is in the strip.
    var spot = CGPoint.zero
    var hovering = false
    /// The press under way does not drag (it cannot, or Escape canceled it): ignored until it ends.
    var ignoresPress = false
    /// The tab the middle button went down on.
    var middlePressed: String?
    /// Hears an event and returns whether it goes on to the app. Only while listening: it holds the strip, and so this.
    private var hears: (@MainActor (NSEvent) -> Bool)?
    private var monitor: Any?
    private var frames: Task<Void, Never>?
    private var grabbing = false

    /// The layout placed the tabs. A new active tab is brought into view once, so the user can scroll away from it.
    func placed(ids: [String], boxes: [CGRect], width: CGFloat, content: CGFloat, active: String?, scrolls: Bool) {
        self.ids = ids
        self.boxes = boxes
        self.width = width
        self.content = scrolls ? max(width, content) : width
        if width > 0, revealed != .some(active) {
            revealed = .some(active)
            if let index = active.flatMap({ ids.firstIndex(of: $0) }),
                let left = NRowSpans.scroll(
                    toShow: boxes[index].minX, boxes[index].maxX, from: offset, height: width, place: .nearest)
            {
                // WebKit scrolls by whole points.
                offset += (left - offset).rounded()
            }
        }
        offset = clamped(offset)
    }

    private func clamped(_ value: CGFloat) -> CGFloat { max(0, min(value, content - width)) }

    /// Scrolls to the right by `step`, as far as the content goes; returns whether it moved.
    func scroll(by step: CGFloat) -> Bool {
        let next = clamped(offset + step)
        guard next != offset else {
            return false
        }
        offset = next
        return true
    }

    /// Brings a tab into view; returns whether it scrolled for it.
    func reveal(_ tabId: String) -> Bool {
        guard let index = ids.firstIndex(of: tabId), boxes.indices.contains(index),
            let left = NRowSpans.scroll(
                toShow: boxes[index].minX, boxes[index].maxX, from: offset, height: width, place: .nearest)
        else {
            return false
        }
        return scroll(by: (left - offset).rounded())
    }

    /// A spot of the strip in its scrolled content.
    func inContent(_ spot: CGPoint) -> CGPoint { CGPoint(x: spot.x + offset, y: spot.y) }

    /// The index of the tab under a spot of the strip, if any.
    func tab(at spot: CGPoint) -> Int? {
        let point = inContent(spot)
        return boxes.firstIndex { $0.contains(point) }
    }

    var isListening: Bool { monitor != nil }

    /// Hears the app's events: the wheel, right and middle clicks and Escape, which SwiftUI on macOS 14 does not tell.
    /// Each of the strip's bodies calls it again while it listens, with its own props.
    @MainActor
    func listen(_ hears: @escaping @MainActor (NSEvent) -> Bool) {
        self.hears = hears
        guard monitor == nil else {
            return
        }
        monitor = NSEvent.addLocalMonitorForEvents(
            matching: [.scrollWheel, .leftMouseDown, .rightMouseDown, .otherMouseDown, .otherMouseUp, .keyDown]
        ) { [weak self] event in
            guard let hears = self?.hears else {
                return event
            }
            return hears(event) ? event : nil
        }
    }

    @MainActor
    func stopListening() {
        if let monitor {
            NSEvent.removeMonitor(monitor)
        }
        monitor = nil
        hears = nil
        middlePressed = nil
    }

    /// A drag starts: a closed hand, and `frame` runs every frame until `endDrag`.
    @MainActor
    func startDrag(frame: @escaping @MainActor () -> Void) {
        endDrag()
        NSCursor.closedHand.push()
        grabbing = true
        frames = Task { @MainActor in
            while !Task.isCancelled {
                frame()
                try? await Task.sleep(for: .milliseconds(16))
            }
        }
    }

    @MainActor
    func endDrag() {
        frames?.cancel()
        frames = nil
        if grabbing {
            NSCursor.pop()
            grabbing = false
        }
    }
}
