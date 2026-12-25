import CoreGraphics

/// How a row's items break onto lines when they do not fit, like CSS `flex-wrap: wrap`.
enum NFlowLines {
    /// The items of each line. An item wider than the room has a line of its own.
    static func lines(_ widths: [CGFloat], gap: CGFloat, room: CGFloat) -> [Range<Int>] {
        var lines: [Range<Int>] = []
        var start = 0
        var used: CGFloat = 0
        for (index, width) in widths.enumerated() {
            let next = index == start ? width : used + gap + width
            // A hair over still fits: widths are sums of fractions.
            if index > start, next > room + 0.01 {
                lines.append(start..<index)
                start = index
                used = width
            } else {
                used = next
            }
        }
        if start < widths.count {
            lines.append(start..<widths.count)
        }
        return lines
    }

    /// A line's length, its gaps included.
    static func length(_ line: Range<Int>, _ widths: [CGFloat], gap: CGFloat) -> CGFloat {
        widths[line].reduce(0, +) + gap * CGFloat(max(0, line.count - 1))
    }
}
