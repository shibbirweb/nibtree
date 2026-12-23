import CoreGraphics
import NibtreeTokens

/// Where a popover's panel goes: above or below its trigger, lined up with the trigger's start or end edge. In a
/// `room` (a panel over the window) it moves back inside when the trigger is near an edge: ui/web
/// logic/popoverPlace.ts.
enum NPopoverPlace {
    /// The top left corner of a panel of size `panel`, in the space `trigger` is in.
    static func corner(
        of panel: CGSize, trigger: CGRect, placement: NPopoverPlacement, align: NPopoverAlign, room: CGSize? = nil
    ) -> CGPoint {
        let offset = GMPopoverTokens.offset
        let y = placement == .above ? trigger.minY - offset - panel.height : trigger.maxY + offset
        let preferred = align == .end ? trigger.maxX - panel.width : trigger.minX
        guard let room else {
            return CGPoint(x: preferred, y: y)
        }
        let inset = GMPopoverTokens.windowInset
        return CGPoint(x: max(inset, min(preferred, room.width - panel.width - inset)), y: y)
    }
}
