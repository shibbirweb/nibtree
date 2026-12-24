import CoreGraphics
import NibtreeTokens

/// Where a format toolbar's tools and dividers sit at a width: FormatToolbar.svelte's two flex rows. The tools go on to
/// a new line where the next one does not fit, as `flex-wrap: wrap` does.
struct NFormatToolbarPlan: Equatable, Sendable {
    /// `.toolbar`'s `border-bottom: 1px solid`.
    static let line: CGFloat = 1
    /// The `gap: 1px` between the tools, between their lines, and between a tool's icon and its chevron.
    static let gap: CGFloat = 1
    static let icon = NIconSize.normal.points
    static let chevron = NIconSize.xsmall.points

    /// Each item's box from the toolbar's top left corner, a divider's without its margins.
    let frames: [CGRect]
    let size: CGSize

    /// Without a `width`, every item is on one line and the toolbar as wide as they are.
    init(items: [NFormatTool?], width: CGFloat?) {
        let padding = GMFormatToolbarTokens.paddingLeft + GMFormatToolbarTokens.paddingRight
        let room = width.map { max(0, $0 - padding) } ?? .infinity
        let (lines, used) = Self.lines(items.map(Self.outerWidth), room: room)
        let heights = lines.map { line in line.map { Self.height(items[$0]) }.max() ?? 0 }
        let content = heights.reduce(0, +) + CGFloat(max(0, lines.count - 1)) * Self.gap
        let edges = 2 * GMFormatToolbarTokens.paddingY + Self.line
        let height = max(GMFormatToolbarTokens.minHeight, content + edges)

        // The lines are centered in the room that the least height leaves.
        var top = GMFormatToolbarTokens.paddingY + (height - edges - content) / 2
        var frames = [CGRect](repeating: .zero, count: items.count)
        for (line, lineHeight) in zip(lines, heights) {
            var x = GMFormatToolbarTokens.paddingLeft
            for index in line {
                let item = items[index]
                var outer = Self.outerWidth(item)
                if item != nil, line.count == 1 {
                    // A tool alone on its line gives way down to the least width.
                    outer = min(outer, max(GMFormatToolbarTokens.toolMinWidth, room))
                }
                let margin = item == nil ? GMSpace.s2 : 0
                let own = Self.height(item)
                frames[index] = CGRect(
                    x: x + margin, y: top + (lineHeight - own) / 2, width: outer - 2 * margin, height: own)
                x += outer + Self.gap
            }
            top += lineHeight + Self.gap
        }
        self.frames = frames
        size = CGSize(width: width ?? used + padding, height: height)
    }

    /// A tool's icon, and the chevron of one that opens a menu.
    static func contentWidth(_ tool: NFormatTool) -> CGFloat {
        icon + (tool.menu ? gap + chevron : 0)
    }

    /// An item's width with its margins.
    private static func outerWidth(_ item: NFormatTool?) -> CGFloat {
        guard let item else {
            return 1 + 2 * GMSpace.s2
        }
        return max(GMFormatToolbarTokens.toolMinWidth, contentWidth(item) + 2 * GMFormatToolbarTokens.toolPaddingX)
    }

    private static func height(_ item: NFormatTool?) -> CGFloat {
        item == nil ? GMFormatToolbarTokens.dividerHeight : GMFormatToolbarTokens.toolHeight
    }

    /// The items' indexes line by line, and the widest line's width.
    private static func lines(_ widths: [CGFloat], room: CGFloat) -> (lines: [[Int]], used: CGFloat) {
        var lines: [[Int]] = []
        var (used, widest): (CGFloat, CGFloat) = (0, 0)
        for (index, width) in widths.enumerated() {
            if lines.isEmpty || used + gap + width > room {
                lines.append([index])
                used = width
            } else {
                lines[lines.count - 1].append(index)
                used += gap + width
            }
            widest = max(widest, used)
        }
        return (lines, widest)
    }
}
