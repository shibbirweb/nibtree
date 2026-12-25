import CoreGraphics
import NibtreeTokens

/// Where the parts of an `NMergeFrame` go, by the numbers of MergeFrame.svelte's flex rows. The titles and the panes
/// each share out their own room, as on the web: a title keeps its padding first, and the gaps between the titles are
/// all as wide as a connector with buttons, also beside a connector that has none.
struct NMergeFramePlan: Equatable, Sendable {
    typealias Span = NDiffFramePlan.Span

    /// The three parts of a row.
    struct Row: Equatable, Sendable {
        var left = Span()
        var result = Span()
        var right = Span()
    }

    let split: NThreeSplit
    /// The room between two titles, which the handles count with too.
    let gap: CGFloat
    /// The connectors' own widths.
    let leftConnector, rightConnector: CGFloat
    /// The titles' height with the line under them.
    let titleHeight: CGFloat

    /// `actionSides` are the connectors with buttons, when the frame has a handler for any (`hasActions`).
    init(split: NThreeSplit, hasActions: Bool, actionSides: [NConnectorSide], titleHeight: CGFloat) {
        let width = { (wide: Bool) in wide ? GMMergeViewTokens.gap : GMMergeViewTokens.ribbonGap }
        self.split = split
        gap = width(hasActions)
        leftConnector = width(hasActions && actionSides.contains(.left))
        rightConnector = width(hasActions && actionSides.contains(.right))
        self.titleHeight = titleHeight
    }

    /// The titles' words, without their padding.
    func titles(width: CGFloat) -> Row {
        shared(width, gaps: (gap, gap), padding: GMMergeViewTokens.labelPaddingX)
    }

    func panes(width: CGFloat) -> Row {
        shared(width, gaps: (leftConnector, rightConnector))
    }

    func connector(_ side: NConnectorSide, width: CGFloat) -> Span {
        let panes = panes(width: width)
        return side == .left
            ? Span(start: panes.left.end, length: leftConnector)
            : Span(start: panes.result.end, length: rightConnector)
    }

    /// The box a handle moves in. Each leaves out the other connector, so the handle's ratio is a share of the width
    /// the panes share.
    func handleBox(_ edge: NThreeSplit.Edge, width: CGFloat) -> Span {
        Span(start: edge == .leftEnd ? 0 : gap, length: max(0, width - gap))
    }

    /// `width` shared out between three parts, each with `padding` at both of its ends.
    private func shared(_ width: CGFloat, gaps: (left: CGFloat, right: CGFloat), padding: CGFloat = 0) -> Row {
        let room = max(0, width - gaps.left - gaps.right - 6 * padding)
        let left = Span(start: padding, length: room * split.leftEnd)
        let result = Span(
            start: left.end + 2 * padding + gaps.left, length: room * (split.rightStart - split.leftEnd))
        let right = Span(start: result.end + 2 * padding + gaps.right, length: room * (1 - split.rightStart))
        return Row(left: left, result: result, right: right)
    }
}
