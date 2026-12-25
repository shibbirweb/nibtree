import NibtreeTokens
import SwiftUI

/// The share math of `NPaneRow`: where each pane goes, and the sizes a handle works with. The row's layout and its
/// canvas both read it, so the panes and the lines always agree.
struct NPaneRowShares: Equatable, Sendable {
    /// A pane's content, after the line at its left edge.
    struct Span: Equatable, Sendable {
        let start: CGFloat
        let length: CGFloat
    }

    /// What the handle after a pane needs, in points.
    struct Handle: Equatable, Sendable {
        let size: Double
        let max: Double
        let defaultSize: Double
    }

    let shares: [Double]
    /// Each pane after the first has a handle's point before its line.
    let resizable: Bool

    /// All shares together; none at all counts as 1.
    var total: Double {
        let sum = shares.reduce(0, +)
        return sum == 0 ? 1 : sum
    }

    /// The points between two panes' contents: the handle's, when there is one, and the line's.
    private var gap: CGFloat { resizable ? 2 : 1 }

    /// Every pane's content in a row `width` wide. Like the web's 0-basis flex items, the panes share only the room
    /// the lines and the handles leave.
    func spans(in width: CGFloat) -> [Span] {
        let room = max(0, width - gap * CGFloat(max(0, shares.count - 1)))
        let total = total
        var start: CGFloat = 0
        return shares.enumerated().map { index, share in
            if index > 0 {
                start += gap
            }
            let span = Span(start: start, length: room * CGFloat(share / total))
            start += span.length
            return span
        }
    }

    /// The handle between pane `index` and the next one: the left pane's share of the whole width, up to what leaves
    /// the right one the smallest pane, and half of the two for a double-click.
    func handle(after index: Int, in width: Double) -> Handle {
        let size = shares[index] / total * width
        let pair = size + shares[index + 1] / total * width
        let smallest = Double(GMPanelMin.pane)
        return Handle(size: size, max: max(smallest, pair - smallest), defaultSize: pair / 2)
    }
}

/// What each subview of a pane row is, so a pane whose content is empty or several views is still placed right.
enum NPaneRowRole: Sendable {
    case pane(Int)
    case lines
    /// The handle before the pane with this index.
    case handle(Int)
}

struct NPaneRowRoleKey: LayoutValueKey {
    static let defaultValue: NPaneRowRole? = nil
}

/// Places the panes by their shares, the canvas of lines over the whole row, and each handle on the point before its
/// pane's line. It takes all the room it is given.
struct NPaneRowLayout: Layout {
    var shares: NPaneRowShares
    var measure: NSplitMeasure
    /// Told the row's width when it changes, once the layout pass is over (a layout must not change state).
    var onWidth: (@MainActor @Sendable (Double) -> Void)?

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        CGSize(width: proposal.width ?? 0, height: proposal.height ?? 0)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        report(bounds.width)
        let spans = shares.spans(in: bounds.width)
        for subview in subviews {
            guard let role = subview[NPaneRowRoleKey.self] else {
                continue
            }
            let (start, length): (CGFloat, CGFloat) =
                switch role {
                case .pane(let index): (spans[index].start, spans[index].length)
                case .lines: (0, bounds.width)
                case .handle(let index): (spans[index].start - 2, 1)
                }
            subview.place(
                at: CGPoint(x: bounds.minX + start, y: bounds.minY), anchor: .topLeading,
                proposal: ProposedViewSize(width: length, height: bounds.height))
        }
    }

    private func report(_ width: Double) {
        guard measure.width != width else {
            return
        }
        measure.width = width
        if let onWidth {
            Task { @MainActor in onWidth(width) }
        }
    }
}
