import SwiftUI

/// A row that goes on in another line when the next child has no room (`flex-wrap: wrap`): an `NStack` with `wrap`. The
/// gap is between the lines too. Each line spreads its children by `justify` and lines them up by `align` on its own.
struct NWrapLayout: Layout {
    let spacing: CGFloat
    let align: NStackAlign
    let justify: NStackJustify
    let insets: EdgeInsets

    struct Line {
        let children: Range<Int>
        let width: CGFloat
        let height: CGFloat
    }

    /// Which children stand together: as many as fit in `room`, and at least one in each line.
    static func breaks(widths: [CGFloat], spacing: CGFloat, room: CGFloat) -> [Range<Int>] {
        var lines: [Range<Int>] = []
        var start = 0
        var used: CGFloat = 0
        for (index, width) in widths.enumerated() {
            // Widths are fractions of a point, whose sum may be off by a hair.
            if index > start, used + spacing + width > room + 0.01 {
                lines.append(start..<index)
                (start, used) = (index, width)
            } else {
                used += (index > start ? spacing : 0) + width
            }
        }
        return widths.isEmpty ? [] : lines + [start..<widths.count]
    }

    /// A child's own size, or what it takes of a line when it is wider than that.
    private func size(of subview: LayoutSubview, room: CGFloat) -> CGSize {
        let natural = subview.sizeThatFits(.unspecified)
        if natural.width > room {
            return subview.sizeThatFits(ProposedViewSize(width: room, height: nil))
        }
        // Text keeps its fractions, which SwiftUI rounds up.
        return CGSize(width: min(subview[NExactWidth.self] ?? natural.width, natural.width), height: natural.height)
    }

    private func lines(of sizes: [CGSize], room: CGFloat) -> [Line] {
        Self.breaks(widths: sizes.map(\.width), spacing: spacing, room: room).map { children in
            let own = sizes[children]
            return Line(
                children: children,
                width: own.reduce(0) { $0 + $1.width } + spacing * CGFloat(children.count - 1),
                height: own.map(\.height).max() ?? 0)
        }
    }

    private func room(_ width: CGFloat?) -> CGFloat {
        max(0, (width ?? .infinity) - insets.leading - insets.trailing)
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let room = room(proposal.width)
        let lines = lines(of: subviews.map { size(of: $0, room: room) }, room: room)
        let widest = (lines.map(\.width).max() ?? 0) + insets.leading + insets.trailing
        let height = lines.reduce(0) { $0 + $1.height } + spacing * CGFloat(max(0, lines.count - 1))
        // As wide as offered, like a CSS block.
        let offered = proposal.width.flatMap { $0.isFinite ? $0 : nil } ?? widest
        return CGSize(width: max(widest, offered), height: height + insets.top + insets.bottom)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let room = room(bounds.width)
        let sizes = subviews.map { size(of: $0, room: room) }
        var top = bounds.minY + insets.top
        for line in lines(of: sizes, room: room) {
            let free = max(0, room - line.width)
            let gaps = CGFloat(line.children.count - 1)
            var left = bounds.minX + insets.leading
            switch justify {
            case .start, .between: break
            case .center: left += free / 2
            case .end: left += free
            }
            let extra = justify == .between && gaps > 0 ? free / gaps : 0
            for index in line.children {
                let align = subviews[index][NStackAlignSelf.self] ?? align
                let height = align == .stretch ? line.height : sizes[index].height
                let offset: CGFloat =
                    switch align {
                    case .start, .stretch: 0
                    case .center: (line.height - height) / 2
                    case .end: line.height - height
                    }
                subviews[index].place(
                    at: CGPoint(x: left, y: top + offset), anchor: .topLeading,
                    proposal: ProposedViewSize(width: sizes[index].width, height: height))
                left += sizes[index].width + spacing + extra
            }
            top += line.height + spacing
        }
    }
}
