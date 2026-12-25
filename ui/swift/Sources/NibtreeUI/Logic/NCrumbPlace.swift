import CoreGraphics
import NibtreeTokens

/// Where a crumb's list opens in its room: under the crumb, or above it when the room below is short, always inside
/// (ui/web logic/crumbs.ts `crumbPlace`).
struct NCrumbPlace: Equatable, Sendable {
    let left: CGFloat
    /// The list's top edge, or its bottom edge when it opens above the crumb; both from the room's top.
    let edge: CGFloat
    let above: Bool
    let width: CGFloat
    let maxHeight: CGFloat

    init(crumb: CGRect, room: CGSize) {
        let (offset, inset) = (GMCrumbPopupTokens.offset, GMCrumbPopupTokens.inset)
        width = min(GMCrumbPopupTokens.width, room.width - 2 * inset)
        left = max(inset, min(crumb.minX - offset - 1, room.width - width - inset))
        // The room on each side, leaving the gap to the crumb and the room's inset (and the list's shadow) free.
        let margin = 3 * offset + inset
        let below = room.height - crumb.maxY - margin
        let over = crumb.minY - margin
        above = below < GMCrumbPopupTokens.roomBelow && over > below
        if above {
            edge = crumb.minY - offset
            maxHeight = min(GMCrumbPopupTokens.maxHeight, over)
        } else {
            edge = crumb.maxY + offset
            maxHeight = max(GMCrumbPopupTokens.minHeight, min(GMCrumbPopupTokens.maxHeight, below))
        }
    }

    func top(height: CGFloat) -> CGFloat { above ? edge - height : edge }
}
