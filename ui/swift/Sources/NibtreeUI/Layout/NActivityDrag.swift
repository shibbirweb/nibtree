import AppKit
import SwiftUI

/// Where a bar is in its window, and what is in it, for a drag that comes from the other bar.
@MainActor
final class NActivityBarBox {
    /// In the window's content, from its top left.
    var frame = CGRect.zero
    var entries: [NActivityEntry] = []
    /// The icon a drag from here took along.
    var dragged: String?

    init() {}
}

/// The icon that is dragged between a window's activity bars, and where it would land (ui/web
/// logic/activityDrag.svelte.ts). `NAppShell` has one for its two bars, so the one under the pointer draws the line
/// while the other one drags; a bar outside a shell has its own.
@MainActor
@Observable
final class NActivityDrag {
    /// The pointer goes this far before a press becomes a drag.
    nonisolated static let threshold: CGFloat = 4

    private(set) var id: String?
    private(set) var target: NActivityTarget?
    @ObservationIgnored private var bars: [NActivityBarSide: NActivityBarBox] = [:]
    /// Escape was pressed: the pointer that is still down moves nothing.
    @ObservationIgnored private var isCancelled = false
    @ObservationIgnored private var hasHand = false

    init() {}

    func add(_ box: NActivityBarBox, side: NActivityBarSide) {
        bars[side] = box
    }

    func remove(_ box: NActivityBarBox, side: NActivityBarSide) {
        if bars[side] === box {
            bars[side] = nil
        }
    }

    /// The target in the bar at `side`, for its line.
    func target(in side: NActivityBarSide) -> NActivityTarget? {
        target?.slot.side == side ? target : nil
    }

    func target(at point: CGPoint) -> NActivityTarget? {
        guard let (side, box) = bars.first(where: { $0.value.frame.contains(point) }) else {
            return nil
        }
        let plan = NActivityBarPlan(box.entries, target: target(in: side), height: box.frame.height)
        return plan.target(at: point.y - box.frame.minY, side: side)
    }

    func move(_ itemId: String, to point: CGPoint) {
        guard !isCancelled else {
            return
        }
        if id == nil {
            id = itemId
            hasHand = true
            NSCursor.closedHand.push()
        }
        let next = target(at: point)
        if next != target {
            target = next
        }
    }

    /// The pointer went up: the icon that moves and its place, if it is over one.
    func drop() -> (id: String, target: NActivityTarget)? {
        let dropped = id.flatMap { id in target.map { (id: id, target: $0) } }
        end()
        isCancelled = false
        return dropped
    }

    /// Escape: whether there was a drag to stop.
    func cancel() -> Bool {
        guard id != nil else {
            return false
        }
        end()
        isCancelled = true
        return true
    }

    /// The bar the icon came from is gone.
    func abandon() {
        end()
        isCancelled = false
    }

    private func end() {
        if hasHand {
            NSCursor.pop()
            hasHand = false
        }
        id = nil
        target = nil
    }
}

private struct NActivityDragKey: EnvironmentKey {
    static let defaultValue: NActivityDrag? = nil
}

extension EnvironmentValues {
    /// The drag that the bars of one shell share.
    var nibtreeActivityDrag: NActivityDrag? {
        get { self[NActivityDragKey.self] }
        set { self[NActivityDragKey.self] = newValue }
    }
}

/// Hears right clicks while the pointer is over a bar, and Escape while an icon is dragged: SwiftUI tells a view of
/// neither. Whatever it does not use goes on to the app.
@MainActor
final class NActivityBarWatch {
    private static let escapeKey: UInt16 = 53
    private var hears: (@MainActor (NSEvent) -> Bool)?
    private var monitor: Any?

    init() {}

    var isRunning: Bool { monitor != nil }

    /// `hears` returns whether it used the event. Called again it replaces the one before.
    func start(_ hears: @escaping @MainActor (NSEvent) -> Bool) {
        self.hears = hears
        guard monitor == nil else {
            return
        }
        monitor = NSEvent.addLocalMonitorForEvents(matching: [.rightMouseDown, .leftMouseDown, .keyDown]) {
            [weak self] event in
            guard let hears = self?.hears else {
                return event
            }
            return hears(event) ? nil : event
        }
    }

    func stop() {
        if let monitor {
            NSEvent.removeMonitor(monitor)
        }
        monitor = nil
        hears = nil
    }

    static func isEscape(_ event: NSEvent) -> Bool {
        event.type == .keyDown && event.keyCode == escapeKey
    }

    /// A right click, or a click with Control.
    static func opensMenu(_ event: NSEvent) -> Bool {
        event.type == .rightMouseDown || event.type == .leftMouseDown && event.modifierFlags.contains(.control)
    }
}
