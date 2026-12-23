import AppKit
import NibtreeTokens
import SwiftUI

/// A pick list's words and sizes, from PickList.svelte's `.list`, `.group` and `.empty` rules.
enum NPickListLook {
    /// The list's own padding, above and below its rows; it scrolls with them.
    static let paddingY = GMSpace.s1
    /// The room between the filter and the list.
    static let gap = GMSpace.s4
    static let headingInsets = EdgeInsets(
        top: GMSpace.s4, leading: GMSpace.s4, bottom: GMPickListTokens.groupPaddingBottom, trailing: GMSpace.s4)
    static let emptyInsets = EdgeInsets(
        top: GMSpace.s5, leading: GMSpace.s4, bottom: GMSpace.s5, trailing: GMSpace.s4)

    /// The most the list takes before it scrolls: `min(var(--pick-list-max-height), 50vh)`, the window's height
    /// standing for the page's.
    static func cap(window: CGFloat?) -> CGFloat {
        min(GMPickListTokens.maxHeight, window.map { $0 / 2 } ?? .infinity)
    }

    /// The same for the window in use now.
    @MainActor
    static var most: CGFloat {
        cap(window: NSApp?.keyWindow?.contentView?.bounds.height)
    }

    /// A group's heading, in small capitals.
    @MainActor
    static func heading(_ text: String) -> NTextSpec {
        let font = NTypography.FontKey(GMTextStyles.body, size: GMFontSize.xsmall, weight: GMFontWeight.semibold)
        return NTextSpec(
            text: text.uppercased(), font: font, kerning: GMLetterSpacing.label * GMFontSize.xsmall, tabular: false,
            truncate: false, line: NTextMetrics.lineBox(font, lineHeight: nil), tone: .textFaint, strike: false)
    }

    /// The words shown when nothing matches.
    @MainActor
    static func empty(_ text: String) -> NTextSpec {
        let font = NTypography.FontKey(GMTextStyles.body)
        return NTextSpec(
            text: text, font: font, kerning: 0, tabular: false, truncate: false,
            line: NTextMetrics.lineBox(font, lineHeight: nil), tone: .textDim, strike: false)
    }
}

/// The room a pick list keeps around one of its views (a heading's padding), so the padding costs no view.
struct NPickListInsets: LayoutValueKey {
    static let defaultValue = EdgeInsets()
}

/// A pick list's headings and items in a column, each as wide as the list, inside the list's padding. With `overflow`
/// it is the whole list, at most `NPickListLook.most` tall, and tells when its rows do not fit; without, it is the
/// content of the scroll view, as tall as its rows.
struct NPickListRows: Layout {
    let overflow: NOptionListOverflow?

    struct Cache {
        var width: CGFloat??
        /// Each view's height with its insets.
        var heights: [CGFloat] = []
        var total: CGFloat = 0
    }

    func makeCache(subviews: Subviews) -> Cache { Cache() }

    func updateCache(_ cache: inout Cache, subviews: Subviews) {
        cache = Cache()
    }

    private func inner(_ width: CGFloat, _ insets: EdgeInsets) -> CGFloat {
        max(0, width - insets.leading - insets.trailing)
    }

    /// Measures the views for this width, once.
    private func measure(_ subviews: Subviews, width: CGFloat?, cache: inout Cache) {
        guard cache.width != .some(width) else {
            return
        }
        cache.width = .some(width)
        cache.heights = subviews.map { subview in
            let insets = subview[NPickListInsets.self]
            let offer = ProposedViewSize(width: width.map { inner($0, insets) }, height: nil)
            return subview.sizeThatFits(offer).height + insets.top + insets.bottom
        }
        cache.total = cache.heights.reduce(2 * NPickListLook.paddingY, +)
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout Cache) -> CGSize {
        let offered = proposal.width.flatMap { $0.isFinite ? $0 : nil }
        measure(subviews, width: offered, cache: &cache)
        let natural = { () -> CGFloat in
            subviews.map { subview in
                let insets = subview[NPickListInsets.self]
                return subview.sizeThatFits(.unspecified).width + insets.leading + insets.trailing
            }.max() ?? 0
        }
        let most = overflow == nil ? CGFloat.infinity : MainActor.assumeIsolated { NPickListLook.most }
        return CGSize(width: offered ?? natural(), height: min(cache.total, most))
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout Cache) {
        measure(subviews, width: bounds.width, cache: &cache)
        if let overflow, cache.total > bounds.height + 0.5 {
            overflow.report()
        }
        var y = bounds.minY + NPickListLook.paddingY
        for (subview, height) in zip(subviews, cache.heights) {
            let insets = subview[NPickListInsets.self]
            subview.place(
                at: CGPoint(x: bounds.minX + insets.leading, y: y + insets.top), anchor: .topLeading,
                proposal: ProposedViewSize(
                    width: inner(bounds.width, insets), height: height - insets.top - insets.bottom))
            y += height
        }
    }
}

/// The box around the scroll view, its only child: as tall as the rows, up to `NPickListLook.most`.
struct NPickListFrame: Layout {
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let offered = proposal.width.flatMap { $0.isFinite ? $0 : nil }
        let rows = subviews.first?.sizeThatFits(ProposedViewSize(width: offered, height: nil)) ?? .zero
        let most = MainActor.assumeIsolated { NPickListLook.most }
        return CGSize(width: offered ?? rows.width, height: min(rows.height, most))
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        subviews.first?.place(at: bounds.origin, anchor: .topLeading, proposal: ProposedViewSize(bounds.size))
    }
}
