import NibtreeTokens
import SwiftUI

/// A legend's color: `faint`, or `dim` in a small form like Commit Options' GPG sign.
public enum NFieldsetLegendTone: String, CaseIterable, Sendable {
    case faint, dim
}

/// A group of options under a legend, like Pull's "Integrate the incoming changes with" and its choices: the Swift
/// side of ui/web `Fieldset` (docs/components/Fieldset.md). The children stack as a column under the legend, each as
/// wide as the group; `disabled` fades the group and turns its controls off, like a disabled HTML fieldset.
public struct NFieldset<Content: View>: View {
    /// Fieldset.svelte's `:disabled` opacity: the web library writes its opacities in the component.
    static var disabledOpacity: Double { 0.55 }

    private let legend: String
    private let disabled: Bool
    private let legendTone: NFieldsetLegendTone
    private let content: Content

    public init(
        legend: String, disabled: Bool = false, legendTone: NFieldsetLegendTone = .faint,
        @ViewBuilder content: () -> Content
    ) {
        self.legend = legend
        self.disabled = disabled
        self.legendTone = legendTone
        self.content = content()
    }

    public var body: some View {
        NFieldsetLayout {
            NText(legend, tone: legendTone == .dim ? .dim : .faint, size: .small)
            content
        }
        .disabled(disabled)
        .opacity(disabled ? Self.disabledOpacity : 1)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(legend)
    }
}

/// The legend over the group's column. It is not one of the group's flex items: only its own margin parts it from the
/// first child.
private struct NFieldsetLayout: Layout {
    private var column: NStackLayout {
        NStackLayout(axis: .vertical, spacing: GMFieldsetTokens.gap, align: .stretch, justify: .start)
    }

    private func legend(_ subviews: Subviews, width: CGFloat?) -> CGSize {
        subviews.first?.sizeThatFits(ProposedViewSize(width: width, height: nil)) ?? .zero
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let legend = legend(subviews, width: proposal.width)
        let views = subviews[min(1, subviews.count)..<subviews.count]
        var sizes = column.makeCache(subviews: views)
        let group = column.sizeThatFits(
            proposal: ProposedViewSize(width: proposal.width, height: nil), subviews: views, cache: &sizes)
        return CGSize(
            width: max(legend.width, group.width, proposal.width ?? 0),
            height: legend.height + GMFieldsetTokens.legendGap + group.height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let legend = legend(subviews, width: bounds.width)
        subviews.first?.place(
            at: bounds.origin, anchor: .topLeading,
            proposal: ProposedViewSize(width: bounds.width, height: legend.height))
        let top = legend.height + GMFieldsetTokens.legendGap
        let box = CGRect(
            x: bounds.minX, y: bounds.minY + top, width: bounds.width, height: max(0, bounds.height - top))
        let views = subviews[min(1, subviews.count)..<subviews.count]
        var sizes = column.makeCache(subviews: views)
        column.placeSubviews(
            in: box, proposal: ProposedViewSize(width: box.width, height: nil), subviews: views, cache: &sizes)
    }
}
