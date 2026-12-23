import CoreGraphics

/// Where a dragged item lands among items in a row (tabs) or a column (rebase steps), from the items' centers: the
/// Swift side of ui/web `logic/reorder.ts`.
public enum NReorder {
    /// Dragging by this many points or less is a click, not a drag.
    static let dragThreshold: CGFloat = 4

    /// The index the item from `from` moves to when the pointer is at `position` along the axis.
    static func dropIndex(centers: [CGFloat], position: CGFloat, from: Int) -> Int {
        guard !centers.isEmpty else {
            return from
        }
        let index = centers.firstIndex { position < $0 } ?? centers.count
        // Moving right or down, the item leaves its own slot, so slots after it shift back by one.
        return index > from ? index - 1 : index
    }

    /// The items with the one at `from` moved to `to`, for a list's `onReorder`.
    public static func movedItems<Item>(_ items: [Item], from: Int, to: Int) -> [Item] {
        guard from != to, items.indices.contains(from) else {
            return items
        }
        var next = items
        let moved = next.remove(at: from)
        next.insert(moved, at: max(0, min(to, next.count)))
        return next
    }
}

/// How a list scrolls while something is dragged near its top or bottom edge: the Swift side of `treeScrollStep` in
/// ui/web `logic/treeDrag.ts`.
enum NDragScroll {
    /// Pointer distance from an edge that scrolls the list, and the fastest step.
    static let edge: CGFloat = 28
    static let maxStep: CGFloat = 14

    /// Points to scroll this frame: up near the top edge, down near the bottom, faster closer to it; far off, none.
    static func step(pointer: CGFloat, top: CGFloat, bottom: CGFloat) -> CGFloat {
        guard pointer >= top - edge, pointer <= bottom + edge else {
            return 0
        }
        let speed = { (depth: CGFloat) -> CGFloat in (min(edge, depth) / edge * maxStep).rounded(.up) }
        if pointer < top + edge {
            return -speed(top + edge - pointer)
        }
        if pointer > bottom - edge {
            return speed(pointer - (bottom - edge))
        }
        return 0
    }
}
