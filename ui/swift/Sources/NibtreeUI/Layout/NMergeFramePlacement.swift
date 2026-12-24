import NibtreeTokens
import SwiftUI

/// What each subview of a merge frame is, so an empty pane is still placed right.
enum NMergeFrameRole: Sendable {
    case face, left, result, right
    case connector(NConnectorSide)
    case handle(NThreeSplit.Edge)
    /// The tooltip over the left or the right title.
    case tip(NConnectorSide)
}

struct NMergeFrameRoleKey: LayoutValueKey {
    static let defaultValue: NMergeFrameRole? = nil
}

/// Places a merge frame's parts: the titles' room on top, and the panes, the connectors and the handles in the rest.
/// It takes all the room it is given.
struct NMergeFramePlacement: Layout {
    let plan: NMergeFramePlan
    let placed: NDiffFramePlaced

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        CGSize(width: proposal.width ?? 0, height: proposal.height ?? 0)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        placed.origin = bounds.origin
        let width = bounds.width
        let top = plan.titleHeight
        let height = max(0, bounds.height - top)
        let panes = plan.panes(width: width)
        let below = { (span: NMergeFramePlan.Span) in
            CGRect(x: span.start, y: top, width: span.length, height: height)
        }
        for subview in subviews {
            guard let role = subview[NMergeFrameRoleKey.self] else {
                continue
            }
            let frame: CGRect =
                switch role {
                case .face: CGRect(origin: .zero, size: bounds.size)
                case .left: below(panes.left)
                case .result: below(panes.result)
                case .right: below(panes.right)
                case .connector(let side): below(plan.connector(side, width: width))
                case .handle(let edge): below(plan.handleBox(edge, width: width))
                case .tip(let side): title(side, width: width)
                }
            subview.place(
                at: CGPoint(x: bounds.minX + frame.minX, y: bounds.minY + frame.minY), anchor: .topLeading,
                proposal: ProposedViewSize(frame.size))
        }
    }

    /// A title's whole box, its padding included.
    private func title(_ side: NConnectorSide, width: CGFloat) -> CGRect {
        let titles = plan.titles(width: width)
        let words = side == .left ? titles.left : titles.right
        return CGRect(x: words.start, y: 0, width: words.length, height: plan.titleHeight)
            .insetBy(dx: -GMMergeViewTokens.labelPaddingX, dy: 0)
    }
}
