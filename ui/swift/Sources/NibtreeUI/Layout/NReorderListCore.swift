import AppKit
import SwiftUI

/// Where one row was placed: its box with the drop line above it and the line under it, and the draggable part in it.
struct NReorderPlace: Equatable, Sendable {
    /// The box's top (its drop line) and height, with the row, its detail and its lines.
    var top: CGFloat
    var height: CGFloat
    /// The draggable row's own height; it starts under the drop line.
    var row: CGFloat

    var center: CGFloat { top + height / 2 }
}

/// A drag under way: the row it lifts and the place it would land.
struct NReorderDrag: Equatable, Sendable {
    let from: Int
    var to: Int

    /// The row whose top edge shows the drop line, the row count for the end of the list; nil while it stays.
    var line: Int? { to == from ? nil : to > from ? to + 1 : to }
}

/// What a reorder list keeps between its bodies without redrawing for it: where its rows are, the view that scrolls
/// them, the drag's scrolling and the pointer's shape.
final class NReorderCore: @unchecked Sendable {
    /// Where the rows' layout stands, fractions kept, and its rows in it.
    var origin = CGPoint.zero
    var places: [NReorderPlace] = []
    /// The top of the drop line after the last row.
    var end: CGFloat = 0
    /// The press under way does not drag (it began off the grip, or Escape canceled it): ignored until it ends.
    var ignoresPress = false
    /// Holds the AppKit view over the rows once the list scrolls (`NListHost`).
    lazy var list = NListCore()
    private var scrolling: Task<Void, Never>?
    private var cursor: NSCursor?

    /// The draggable row under `y`, if any: not a heading, a detail or a line.
    func row(at y: CGFloat) -> Int? {
        places.firstIndex { place in
            let top = place.top + NReorderListLook.dropLine
            return y >= top && y < top + place.row
        }
    }

    /// Scrolls a row into view, once the change under way is laid out.
    @MainActor
    func reveal(_ index: Int) {
        DispatchQueue.main.asyncAfter(deadline: .now() + 1 / 60) { [weak self] in
            MainActor.assumeIsolated {
                guard let self, self.places.indices.contains(index) else {
                    return
                }
                let top = self.places[index].top + NReorderListLook.dropLine
                self.list.host?.show(top: top, bottom: top + self.places[index].row, place: .nearest)
            }
        }
    }

    /// Scrolls the list each frame while the drag is near its edges; `moved` hears where the pointer is in the rows.
    @MainActor
    func startScrolling(moved: @escaping @MainActor (CGFloat) -> Void) {
        scrolling?.cancel()
        scrolling = Task { @MainActor [weak self] in
            while !Task.isCancelled, let host = self?.list.host, host.window != nil {
                if let pointer = host.dragScroll() {
                    moved(pointer)
                }
                try? await Task.sleep(for: .milliseconds(16))
            }
        }
    }

    @MainActor
    func stopScrolling() {
        scrolling?.cancel()
        scrolling = nil
    }

    /// The pointer's shape over the list; nil for the usual one.
    @MainActor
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
}

extension NListHostView {
    /// Scrolls one step while the pointer is near the list's top or bottom edge; returns the pointer's place in the
    /// rows after it, or nil when nothing scrolled.
    func dragScroll() -> CGFloat? {
        guard let window, let clip = enclosingScrollView?.contentView else {
            return nil
        }
        let seen = convert(clip.bounds, from: clip)
        let pointer = { self.convert(window.mouseLocationOutsideOfEventStream, from: nil).y }
        let step = NDragScroll.step(pointer: pointer(), top: seen.minY, bottom: seen.maxY)
        guard step != 0 else {
            return nil
        }
        let edge = (step < 0 ? seen.minY : seen.maxY) + step
        show(top: edge, bottom: edge, place: .nearest)
        return pointer()
    }
}
