import CoreGraphics

/// A rendered block's first source line (0-based) and where the block starts in the page.
struct NMarkdownAnchor: Equatable, Sendable {
    let line: Int
    var top: CGFloat
}

/// Which source line is where in a preview: a port of ui/web's markdown/scrollSync.ts. Between two blocks the place is
/// in proportion, both ways, with the document's start and end as fixed points.
struct NMarkdownLineMap {
    private struct Point {
        let line: Double
        let top: Double
    }

    private var points: [Point] = []

    /// `anchors` in document order; one that goes back in lines or in the page is skipped.
    init(anchors: [NMarkdownAnchor], lineCount: Int, height: CGFloat) {
        for anchor in anchors {
            let point = Point(line: Double(anchor.line), top: Double(anchor.top))
            if let last = points.last, point.line <= last.line || point.top < last.top {
                continue
            }
            points.append(point)
        }
        if points.first.map({ $0.line > 0 }) ?? true {
            points.insert(Point(line: 0, top: 0), at: 0)
        }
        if let last = points.last, Double(lineCount) > last.line, Double(height) >= last.top {
            points.append(Point(line: Double(lineCount), top: Double(height)))
        }
    }

    /// Where a (fractional) source line is in the page.
    func offset(line: Double) -> CGFloat {
        CGFloat(value(at: line, from: \.line, to: \.top))
    }

    /// The (fractional) source line at an offset in the page.
    func line(offset: CGFloat) -> Double {
        value(at: Double(offset), from: \.top, to: \.line)
    }

    private func value(at spot: Double, from key: KeyPath<Point, Double>, to other: KeyPath<Point, Double>) -> Double {
        var (low, high) = (0, points.count - 1)
        while low < high {
            let middle = (low + high + 1) / 2
            if points[middle][keyPath: key] <= spot {
                low = middle
            } else {
                high = middle - 1
            }
        }
        let start = points[low]
        guard low + 1 < points.count else {
            return start[keyPath: other]
        }
        let end = points[low + 1]
        let room = end[keyPath: key] - start[keyPath: key]
        if room == 0 {
            return start[keyPath: other]
        }
        let share = (spot - start[keyPath: key]) / room
        return start[keyPath: other] + share * (end[keyPath: other] - start[keyPath: other])
    }
}
