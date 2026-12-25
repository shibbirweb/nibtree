import CoreGraphics
import NibtreeTokens

/// Where the header of an `NPeekPanel` puts its items, as PeekPanel.svelte's flex row does: the title, the quieter
/// detail, a gap that takes the free room, then the actions at the end.
enum NPeekPanelLogic {
    /// An item's left edge, from the panel's, and its width.
    struct Span: Equatable, Sendable {
        let start: CGFloat
        let length: CGFloat
    }

    struct Row: Equatable, Sendable {
        let detail: Span?
        let actions: [Span]
    }

    /// The items' own widths, the gaps between them and the padding: the header's width with nothing cut.
    static func natural(title: CGFloat, detail: CGFloat?, actions: [CGFloat]) -> CGFloat {
        let items: CGFloat = actions.reduce(title + (detail ?? 0), +)
        return items + around(detail: detail != nil, actions: actions.count)
    }

    /// The items in a header `width` wide. When they do not fit, the detail gives way down to nothing and each action
    /// down to the compact button's least width; the title never does, so a longer one pushes the actions out.
    static func row(title: CGFloat, detail: CGFloat?, actions: [CGFloat], width: CGFloat) -> Row {
        var basis: [CGFloat] = [title]
        var least: [CGFloat] = [title]
        if let detail {
            basis.append(detail)
            least.append(0)
        }
        // A button shrinks by its content's width, without its padding.
        var inner = basis
        for action in actions {
            basis.append(action)
            inner.append(max(0, action - 2 * GMIconButtonTokens.paddingX))
            least.append(min(action, GMIconButtonTokens.sizeCompact))
        }
        let available = width - around(detail: detail != nil, actions: actions.count)
        let widths = NCrumbMath.widths(
            basis: basis, inner: inner, least: least, shrink: basis.map { _ in 1 }, available: available)
        let free = max(0, available - widths.reduce(0, +))
        var start = GMPeekPanelTokens.paddingX + title + GMPeekPanelTokens.gap
        var shown: Span?
        if detail != nil {
            shown = Span(start: start, length: widths[1])
            start += widths[1] + GMPeekPanelTokens.gap
        }
        start += free + GMPeekPanelTokens.gap
        var spans: [Span] = []
        for length in widths.suffix(actions.count) {
            spans.append(Span(start: start, length: length))
            start += length + GMPeekPanelTokens.gap
        }
        return Row(detail: shown, actions: spans)
    }

    /// The padding, and a gap between each two items: the title, the detail, the free room and the actions.
    private static func around(detail: Bool, actions: Int) -> CGFloat {
        2 * GMPeekPanelTokens.paddingX + CGFloat((detail ? 2 : 1) + actions) * GMPeekPanelTokens.gap
    }
}
