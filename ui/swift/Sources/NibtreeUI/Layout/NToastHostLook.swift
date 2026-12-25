import NibtreeTokens
import SwiftUI

/// Where ToastHost.svelte's fixed column puts its toasts: in the bottom right corner inset by the tokens, the newest
/// (last) at the bottom, every toast's right edge on the inset. Toasts with no room left go off the top.
enum NToastHostLook {
    /// The width a toast may take in a room `width` wide: `calc(100vw - 2 * var(--toast-offset-right))`.
    static func offer(_ width: CGFloat) -> CGFloat {
        max(0, width - 2 * GMToastTokens.offsetRight)
    }

    /// Each toast's top left corner in a room of size `room`.
    static func spots(_ sizes: [CGSize], in room: CGSize) -> [CGPoint] {
        let gaps = CGFloat(max(0, sizes.count - 1)) * GMToastTokens.gap
        let heights: CGFloat = sizes.reduce(0) { $0 + $1.height }
        let right = room.width - GMToastTokens.offsetRight
        var top = room.height - GMToastTokens.offsetBottom - gaps - heights
        return sizes.map { size in
            defer { top += size.height + GMToastTokens.gap }
            return CGPoint(x: right - size.width, y: top)
        }
    }
}

/// The whole room on offer, with the toasts where `NToastHostLook` puts them.
struct NToastHostLayout: Layout {
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        proposal.replacingUnspecifiedDimensions(by: .zero)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let offer = ProposedViewSize(width: NToastHostLook.offer(bounds.width), height: nil)
        let spots = NToastHostLook.spots(subviews.map { $0.sizeThatFits(offer) }, in: bounds.size)
        for (toast, spot) in zip(subviews, spots) {
            toast.place(
                at: CGPoint(x: bounds.minX + spot.x, y: bounds.minY + spot.y), anchor: .topLeading, proposal: offer)
        }
    }
}
