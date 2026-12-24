import CoreGraphics
import NibtreeTokens

/// Where the parts of an `NDiffFrame` go, by the numbers of DiffFrame.svelte's flex rows. The labels, the find bars and
/// the panes each share out their own room, as on the web: a label keeps its padding first, and the panes leave the
/// ruler out.
struct NDiffFramePlan: Equatable, Sendable {
    /// A part's left edge, from the frame's, and its width.
    struct Span: Equatable, Sendable {
        var start: CGFloat = 0
        var length: CGFloat = 0

        var end: CGFloat { start + length }
    }

    /// The two sides of a row and what is between them. Inline has only the modified side.
    struct Sides: Equatable, Sendable {
        var original = Span()
        var gap = Span()
        var modified = Span()
    }

    /// The CSS `1px solid` lines.
    static let line: CGFloat = 1

    let layout: NDiffFrameLayout
    /// The connector's width without its lines; nil when only a line is between the sides.
    let connector: CGFloat?
    let hasRuler: Bool
    let hasLabels: Bool
    let ratio: Double

    /// The connector shows only side by side.
    init(layout: NDiffFrameLayout, connector: CGFloat?, hasRuler: Bool, hasLabels: Bool, ratio: Double) {
        self.layout = layout
        self.connector = layout == .split ? connector : nil
        self.hasRuler = hasRuler
        self.hasLabels = hasLabels
        self.ratio = ratio
    }

    var labelsHeight: CGFloat { hasLabels ? GMDiffLabelsTokens.height : 0 }
    var rulerWidth: CGFloat { hasRuler ? GMDiffFrameTokens.ruler : 0 }

    /// The room that belongs to neither side, for the handle between them.
    var gutter: CGFloat { (connector ?? 0) + rulerWidth }

    private var between: CGFloat { connector ?? Self.line }

    /// `room` shared out between two sides, each with `padding` at both of its ends.
    private func shared(_ width: CGFloat, padding: CGFloat = 0) -> Sides {
        let room = max(0, width - between - 4 * padding)
        let left = room * ratio
        let gap = Span(start: left + 2 * padding, length: between)
        return Sides(
            original: Span(start: padding, length: left), gap: gap,
            modified: Span(start: gap.end + padding, length: max(0, room - left)))
    }

    /// The labels' words. The inline label takes only the modified side's share of the row, as on the web.
    func labels(width: CGFloat) -> Sides {
        let padding = GMDiffLabelsTokens.paddingX
        guard layout == .inline else {
            return shared(width, padding: padding)
        }
        return Sides(modified: Span(start: padding, length: max(0, width - 2 * padding) * (1 - ratio)))
    }

    /// The find bars. The inline one takes only the modified side's share of the row, as on the web.
    func findBars(width: CGFloat) -> Sides {
        layout == .split ? shared(width) : Sides(modified: Span(length: width * (1 - ratio)))
    }

    /// The panes, which stop short of the ruler.
    func panes(width: CGFloat) -> Sides {
        let room = max(0, width - rulerWidth)
        return layout == .split ? shared(room) : Sides(modified: Span(length: room))
    }

    /// The connector with a line on each side. It is wider than the gap by those lines, so it covers the first points
    /// of the modified side, as on the web.
    func connectorSpan(width: CGFloat) -> Span? {
        connector.map { Span(start: panes(width: width).gap.start, length: $0 + 2 * Self.line) }
    }

    /// The names of an inline label, `room` wide: both give way in proportion to their length, the arrow between them
    /// does not.
    static func joined(original: CGFloat, modified: CGFloat, arrow: CGFloat, room: CGFloat) -> Sides {
        let gap = GMDiffLabelsTokens.gap
        let widths = NShrinkRow.widths(
            natural: [original, arrow, modified], least: [0, arrow, 0], room: max(0, room - 2 * gap))
        let first = Span(length: widths[0])
        let middle = Span(start: first.end + gap, length: arrow)
        return Sides(original: first, gap: middle, modified: Span(start: middle.end + gap, length: widths[2]))
    }
}
