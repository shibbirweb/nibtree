import CoreGraphics

/// Where a tab strip's tabs, its + button and what follows them go: the flexbox rules of TabStrip.svelte, inside the
/// strip's bottom line and before any scrolling.
struct NTabStripPlan: Equatable, Sendable {
    struct Item: Equatable, Sendable {
        var size: CGSize
        /// Room kept on its left and right.
        var margin: CGFloat = 0
        /// Takes a share of the free width, starting from nothing (a spacer after the tabs).
        var grows = false
        /// Gives way when the row is too narrow (a single tab).
        var shrinks = false
        /// Centered in its row at its own height; the others start at the top and are as high as the row.
        var centers = false
    }

    struct Space: Equatable, Sendable {
        var gap: CGFloat = 0
        var rowGap: CGFloat = 0
        var paddingX: CGFloat = 0
        var paddingY: CGFloat = 0
        /// The least height, padding included.
        var height: CGFloat
        var wraps = false
        /// The free width goes on both sides of the row, not after it.
        var centers = false
    }

    /// Slack for sums of fractional widths that should just fit.
    private static let slack: CGFloat = 0.01

    /// One box per item, in order.
    private(set) var frames: [CGRect]
    /// The content's size, padding included: wider than the strip when it scrolls.
    private(set) var width: CGFloat = 0
    private(set) var height: CGFloat

    /// Without a width everything stands in one row at its own size.
    init(_ items: [Item], in space: Space, width: CGFloat?) {
        frames = Array(repeating: .zero, count: items.count)
        height = space.height
        let room = width.map { max(0, $0 - 2 * space.paddingX) }
        let lines = Self.lines(items, space: space, room: space.wraps ? room : nil)
        var heights = lines.map { line in line.map { items[$0].size.height }.max() ?? 0 }
        let least = space.height - 2 * space.paddingY
        let gaps = space.rowGap * CGFloat(max(0, lines.count - 1))
        if space.wraps {
            // `align-content: normal` stretches the rows over the height left.
            let free = max(0, least - heights.reduce(gaps, +)) / CGFloat(max(1, lines.count))
            heights = heights.map { $0 + free }
            height = max(space.height, heights.reduce(gaps, +) + 2 * space.paddingY)
        } else {
            heights = heights.map { _ in least }
        }
        var y = space.paddingY
        for (line, lineHeight) in zip(lines, heights) {
            place(line, of: items, space: space, room: room, y: y, height: lineHeight)
            y += lineHeight + space.rowGap
        }
    }

    /// The items of each row: a new one starts where the next item does not fit in `room`.
    private static func lines(_ items: [Item], space: Space, room: CGFloat?) -> [[Int]] {
        var lines: [[Int]] = []
        var used: CGFloat = 0
        for (index, item) in items.enumerated() {
            let length = item.size.width + 2 * item.margin
            if let last = lines.indices.last, used + space.gap + length <= (room ?? .infinity) + slack {
                lines[last].append(index)
                used += space.gap + length
            } else {
                lines.append([index])
                used = length
            }
        }
        return lines
    }

    private mutating func place(
        _ line: [Int], of items: [Item], space: Space, room: CGFloat?, y: CGFloat, height: CGFloat
    ) {
        var widths = line.map { items[$0].size.width }
        let fixed = line.reduce(space.gap * CGFloat(line.count - 1)) { $0 + 2 * items[$1].margin }
        let growing = line.filter { items[$0].grows }.count
        if let room, growing > 0 {
            let others = zip(line, widths).reduce(fixed) { $0 + (items[$1.0].grows ? 0 : $1.1) }
            let share = max(0, room - others) / CGFloat(growing)
            widths = zip(line, widths).map { items[$0].grows ? share : $1 }
        }
        let natural = widths.reduce(fixed, +)
        let shrinking: CGFloat = zip(line, widths).reduce(0) { $0 + (items[$1.0].shrinks ? $1.1 : 0) }
        if let room, natural > room, shrinking > 0 {
            let left = max(0, 1 - (natural - room) / shrinking)
            widths = zip(line, widths).map { items[$0].shrinks ? $1 * left : $1 }
        }
        let used = widths.reduce(fixed, +)
        var x = space.paddingX + (space.centers ? max(0, (room ?? used) - used) / 2 : 0)
        for (index, itemWidth) in zip(line, widths) {
            let item = items[index]
            let itemHeight = item.centers ? item.size.height : height
            frames[index] = CGRect(
                x: x + item.margin, y: y + (height - itemHeight) / 2, width: itemWidth, height: itemHeight)
            x += itemWidth + 2 * item.margin + space.gap
        }
        width = max(width, x - space.gap + space.paddingX)
    }
}
