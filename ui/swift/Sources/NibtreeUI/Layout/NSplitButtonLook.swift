import NibtreeTokens
import SwiftUI

/// A split button's two halves, each a button's look: SplitButton.svelte's rules over Button.svelte's.
struct NSplitButtonLook: Sendable {
    /// SplitButton.svelte's `margin-left: 1px` between the halves.
    nonisolated static let gap: CGFloat = 1

    let main: NButtonLook
    let arrow: NButtonLook

    @MainActor
    init(text: String, variant: NSplitButtonVariant, size: NSplitButtonSize, icon: GMIconName?) {
        func half(_ words: String, icon: GMIconName?) -> NButtonLook {
            NButtonLook(
                words: words, variant: variant == .primary ? .primary : .default,
                size: size == .small ? .small : .normal, icon: icon, trailingIcon: nil, layout: nil,
                layoutActive: false, spinning: false, pressed: false, count: nil, fill: false, labelled: false)
        }
        var main = half(text, icon: icon)
        main.joined = .trailing
        self.main = main
        var arrow = half("", icon: .chevronDown)
        arrow.joined = .leading
        arrow.iconSize = .medium
        arrow.paddingX = GMSplitButtonTokens.arrowPaddingX
        self.arrow = arrow
    }
}

/// The main half, the arrow beside it, and over the arrow the open menu's mark. A column that stretches it leaves the
/// halves at its start, as wide as they are (`flex: none`).
struct NSplitButtonFrame: Layout {
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let halves = subviews.prefix(2).map { $0.sizeThatFits(.unspecified) }
        let natural = halves.reduce(NSplitButtonLook.gap) { $0 + $1.width }
        let height = halves.map(\.height).max() ?? 0
        guard let offer = proposal.width, offer.isFinite else {
            return CGSize(width: natural, height: height)
        }
        return CGSize(width: max(offer, natural), height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var spot = CGRect(origin: bounds.origin, size: .zero)
        for (index, subview) in subviews.enumerated() {
            // The mark, after the halves, lies on the arrow.
            if index < 2 {
                spot.origin.x = index == 0 ? bounds.minX : spot.maxX + NSplitButtonLook.gap
                spot.size = subview.sizeThatFits(.unspecified)
            }
            subview.place(at: spot.origin, anchor: .topLeading, proposal: ProposedViewSize(spot.size))
        }
    }
}
