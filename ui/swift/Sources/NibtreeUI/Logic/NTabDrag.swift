import CoreGraphics

/// Dragging a tab in a strip: the other tabs slide aside while the dragged one follows the pointer. The Swift side of
/// ui/web `logic/tabDrag.ts`. The gap a drop lands in comes from where the tabs were when the drag started, so the
/// sliding does not feed back into the target. Boxes and points are in the strip's scrolled content.
struct NTabDrag: Equatable, Sendable {
    /// How long the others take to slide aside, in seconds (`SLIDE_MS` of `logic/slide.ts`).
    static let slide = 0.12
    /// Points from a single row's edge where a drag scrolls the strip, and the fastest step per frame.
    static let edge: CGFloat = 24
    static let maxStep: CGFloat = 12
    /// What one line of a wheel with no exact deltas scrolls, as in WebKit.
    static let wheelLine: CGFloat = 40

    let id: String
    /// The dragged tab's index when the drag started.
    let from: Int
    /// The tabs' boxes when the drag started.
    let boxes: [CGRect]
    /// Where in the tab it was grabbed.
    let grab: CGPoint
    /// Where a drop would land: 0 before the first tab, the tab count after the last.
    var gap: Int

    init(id: String, from: Int, boxes: [CGRect], start: CGPoint) {
        self.id = id
        self.from = from
        self.boxes = boxes
        let origin = boxes.indices.contains(from) ? boxes[from].origin : start
        grab = CGPoint(x: start.x - origin.x, y: start.y - origin.y)
        gap = from
    }

    /// The dragged tab's box.
    var box: CGRect { boxes.indices.contains(from) ? boxes[from] : .zero }

    /// The index the tab takes when dropped (its own slot leaves the row first).
    var to: Int { gap > from ? gap - 1 : gap }

    /// The dragged tab's corner with the pointer at `point`: anywhere in wrapped rows, only sideways and inside the
    /// `content` width in a single row.
    func corner(at point: CGPoint, content: CGFloat, wrapped: Bool) -> CGPoint {
        let left = point.x - grab.x
        guard !wrapped else {
            return CGPoint(x: left, y: point.y - grab.y)
        }
        return CGPoint(x: max(0, min(left, content - box.width)), y: box.minY)
    }

    /// The gap for a pointer at `point`. With `wrapped` rows the nearest row counts first; in a single row only `x`
    /// matters. Past a tab's middle, the drop goes after it.
    static func gap(boxes: [CGRect], at point: CGPoint, wrapped: Bool) -> Int {
        var row = Array(boxes.indices)
        if wrapped {
            let distance = { (index: Int) -> CGFloat in abs(boxes[index].midY - point.y) }
            guard let nearest = row.min(by: { distance($0) < distance($1) }) else {
                return 0
            }
            row = row.filter { boxes[$0].minY == boxes[nearest].minY }
        }
        return row.first { point.x < boxes[$0].midX } ?? row.last.map { $0 + 1 } ?? 0
    }

    /// Sideways scroll step for a pointer near the strip's left or right edge while dragging.
    static func edgeStep(x: CGFloat, left: CGFloat, right: CGFloat) -> CGFloat {
        let speed = { (depth: CGFloat) -> CGFloat in (min(edge, depth) / edge * maxStep).rounded(.up) }
        if x < left + edge {
            return -speed(left + edge - x)
        }
        if x > right - edge {
            return speed(x - (right - edge))
        }
        return 0
    }

    /// How far a wheel or a trackpad scrolls a single row to the right, from an event's deltas (positive ones move
    /// the content right or down). A mostly vertical one scrolls it sideways too; with Ctrl or Cmd (`held`) not at all.
    static func wheelStep(deltaX: CGFloat, deltaY: CGFloat, exact: Bool, held: Bool) -> CGFloat {
        guard !held else {
            return 0
        }
        let delta = abs(deltaY) > abs(deltaX) ? deltaY : deltaX
        return -delta * (exact ? 1 : wheelLine)
    }
}
