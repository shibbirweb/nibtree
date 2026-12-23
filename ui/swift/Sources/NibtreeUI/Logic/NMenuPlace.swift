import CoreGraphics
import NibtreeTokens

/// Where a menu opens in the room it floats over: menuModel.ts's `placeMenu`.
enum NMenuPlace {
    /// Between a menu and the room's edges.
    static let margin = GMSpace.s2

    /// Where a button's menu opens: just under the button, at its left edge, or its right edge with `alignEnd`.
    static func point(below button: CGRect, alignEnd: Bool) -> CGPoint {
        CGPoint(x: alignEnd ? button.maxX : button.minX, y: button.maxY + GMSpace.s1)
    }

    /// The top left corner of a menu of `size` opened at a point (its right edge there with `alignEnd`), moved back
    /// inside the room when it would not fit.
    static func corner(of size: CGSize, at point: CGPoint, alignEnd: Bool, room: CGSize) -> CGPoint {
        let wanted = alignEnd ? point.x - size.width : point.x
        let left = max(margin, min(wanted, room.width - size.width - margin))
        let fits = point.y + size.height <= room.height - margin
        return CGPoint(x: left, y: fits ? point.y : max(margin, room.height - size.height - margin))
    }

    /// The boxes of an open menu and its submenus. A submenu opens beside its row, lined up with the row's text.
    /// `scrolled` is how far each menu's rows are scrolled up.
    static func boxes(
        _ looks: [NMenuLook], open: [Int], at point: CGPoint, alignEnd: Bool, scrolled: [CGFloat], room: CGSize
    ) -> [CGRect] {
        // The web's `max-height: calc(100vh - var(--space-4))`.
        let tallest = max(0, room.height - GMSpace.s4)
        var boxes: [CGRect] = []
        for (depth, look) in looks.enumerated() {
            let size = CGSize(width: look.size.width, height: min(look.size.height, tallest))
            var spot = point
            if depth > 0 {
                let (parent, above) = (boxes[depth - 1], looks[depth - 1])
                let row = above.rows[open[depth - 1]]
                let up = above.size.height > parent.height ? scrolled[depth - 1] : 0
                spot = CGPoint(
                    x: parent.maxX - NMenuLook.inset + GMSpace.s1,
                    y: parent.minY + NMenuLook.border + row.top - up - GMSpace.s2)
            }
            let corner = corner(of: size, at: spot, alignEnd: depth == 0 && alignEnd, room: room)
            boxes.append(CGRect(origin: corner, size: size))
        }
        return boxes
    }
}
