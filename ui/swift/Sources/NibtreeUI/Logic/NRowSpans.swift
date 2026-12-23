import CoreGraphics

/// Where a scrolled row should end up: in view with the least scrolling, or in the middle.
public enum NRevealPlace: Sendable {
    case nearest, center
}

/// Where each row of a list starts and ends: every row as tall as the next, or each its own height. It tells which rows
/// are in view and where to scroll. The Swift side of ui/web `logic/rowOffsets.ts`, `virtualWindow.ts` and
/// `listScroll.ts`.
enum NRowSpans: Equatable, Sendable {
    case even(count: Int, height: CGFloat)
    /// Each row's top, then the total height.
    case tops([CGFloat])

    /// How close to the end, in points, the next page starts loading.
    static let nearEnd: CGFloat = 200
    /// Within this many points of the bottom still counts as at the bottom (fractional scroll positions).
    static let bottomSlack: CGFloat = 4

    init(heights: some Sequence<CGFloat>) {
        var tops: [CGFloat] = [0]
        var top: CGFloat = 0
        for height in heights {
            top += height
            tops.append(top)
        }
        self = .tops(tops)
    }

    var count: Int {
        switch self {
        case .even(let count, _): count
        case .tops(let tops): max(0, tops.count - 1)
        }
    }

    var total: CGFloat { top(count) }

    /// A row's top; the total height for the row after the last.
    func top(_ index: Int) -> CGFloat {
        switch self {
        case .even(_, let height): CGFloat(index) * height
        case .tops(let tops): tops.indices.contains(index) ? tops[index] : tops.last ?? 0
        }
    }

    /// The row under `y`, if any.
    func index(at y: CGFloat) -> Int? {
        y >= 0 && y < total ? row(at: y) : nil
    }

    /// The first row whose bottom is below `y`, by binary search; the last one past the end.
    private func row(at y: CGFloat) -> Int {
        var (low, high) = (0, max(0, count - 1))
        while low < high {
            let middle = (low + high) / 2
            if top(middle + 1) <= y {
                low = middle + 1
            } else {
                high = middle
            }
        }
        return low
    }

    /// The rows to draw in a view `height` tall scrolled to `top`: those in view, and `overscan` more on each side.
    func window(top: CGFloat, height: CGFloat, overscan: Int = 8) -> Range<Int> {
        guard count > 0 else {
            return 0..<0
        }
        let first = max(0, row(at: top) - overscan)
        return first..<max(first, min(count, row(at: top + height) + 1 + overscan))
    }

    /// The scroll position that shows a box from `top` to `bottom`; nil when it is in view already.
    /// `onlyHidden` leaves a box in view alone for `center` too, which otherwise always moves it to the middle.
    static func scroll(
        toShow top: CGFloat, _ bottom: CGFloat, from current: CGFloat, height: CGFloat, place: NRevealPlace,
        onlyHidden: Bool = false
    ) -> CGFloat? {
        if place == .center {
            if onlyHidden, scroll(toShow: top, bottom, from: current, height: height, place: .nearest) == nil {
                return nil
            }
            return max(0, ((top + bottom - height) / 2).rounded())
        }
        if top < current {
            return top
        }
        return bottom > current + height ? min(top, bottom - height) : nil
    }

    static func isNearEnd(top: CGFloat, height: CGFloat, total: CGFloat) -> Bool {
        top + height >= total - nearEnd
    }

    static func isAtBottom(top: CGFloat, height: CGFloat, total: CGFloat) -> Bool {
        top + height >= total - bottomSlack
    }
}
