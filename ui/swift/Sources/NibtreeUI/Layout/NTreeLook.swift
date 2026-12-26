import AppKit
import NibtreeTokens
import SwiftUI

/// Where the layout put a tree and its list of rows, in the tree's own space.
final class NTreePlaced: @unchecked Sendable {
    var size = CGSize.zero
    var list = CGRect.zero
}

/// What a view in a tree's layout is.
enum NTreePart: LayoutValueKey {
    /// A row, which has its `NListIndex`.
    case row
    /// Behind the rows or over them, on all of the tree.
    case cover
    case message
    /// The list that scrolls the rows, once they do not fit.
    case list

    static let defaultValue = NTreePart.row
}

/// Tree.svelte's `.tree`: the empty message, when there is one, above the rows, with the token padding over and under
/// them. It takes the height on offer, else its content's; a list with a set height keeps it. The rows are in this
/// layout while they fit, and `overflow` hears when they do not.
struct NTreeFrame: Layout {
    let look: NVirtualListLook
    let placed: NTreePlaced
    let overflow: NOptionListOverflow?

    /// Where a row past the end of the list waits for the scroll view.
    private static let away: CGFloat = -100_000

    private func views(_ part: NTreePart, _ subviews: Subviews) -> [LayoutSubview] {
        subviews.filter { $0[NTreePart.self] == part }
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let offered = proposal.width.flatMap { $0.isFinite ? $0 : nil }
        let width = offered ?? subviews.filter { $0[NTreePart.self] != .cover }
            .map { $0.sizeThatFits(.unspecified).width }.max() ?? 0
        if let height = proposal.height, height.isFinite {
            return CGSize(width: width, height: height)
        }
        let offer = ProposedViewSize(width: width, height: nil)
        let messages = views(.message, subviews).reduce(0) { $0 + $1.sizeThatFits(offer).height }
        return CGSize(
            width: width, height: messages + look.whole(offered: nil) + 2 * GMTreeTokens.paddingY)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var y = bounds.minY + GMTreeTokens.paddingY
        let offer = ProposedViewSize(width: bounds.width, height: nil)
        for message in views(.message, subviews) {
            message.place(at: CGPoint(x: bounds.minX, y: y), anchor: .topLeading, proposal: offer)
            y += message.sizeThatFits(offer).height
        }
        let height = look.whole(offered: max(0, bounds.maxY - GMTreeTokens.paddingY - y))
        placed.size = bounds.size
        placed.list = CGRect(x: 0, y: y - bounds.minY, width: bounds.width, height: height)
        let spans = look.spans
        if let overflow, spans.total > height + 0.5 {
            overflow.report()
        }
        for subview in subviews {
            switch subview[NTreePart.self] {
            case .cover:
                subview.place(at: bounds.origin, anchor: .topLeading, proposal: ProposedViewSize(bounds.size))
            case .list:
                subview.place(
                    at: CGPoint(x: bounds.minX, y: y), anchor: .topLeading,
                    proposal: ProposedViewSize(width: bounds.width, height: height))
            case .row:
                let index = max(0, subview[NListIndex.self])
                let hidden = spans.top(index) >= height
                subview.place(
                    at: CGPoint(x: hidden ? Self.away : bounds.minX, y: y + spans.top(index)), anchor: .topLeading,
                    proposal: offer)
            case .message:
                break
            }
        }
    }
}

/// Tree.svelte's `.drop-root`: a drop goes to the top level, so the whole tree is tinted and outlined.
struct NTreeDropRoot: View {
    /// `color-mix(... 8%, transparent)`.
    private static let tint: CGFloat = 0.08
    /// The outline's `inset 0 0 0 1px`.
    private static let line: CGFloat = 1

    var body: some View {
        Canvas(opaque: false, rendersAsynchronously: false) { context, size in
            MainActor.assumeIsolated {
                let accent = context.environment.nibtreePalette.cgColor(.accent)
                let box = CGRect(origin: .zero, size: size)
                context.withCGContext { cg in
                    cg.setFillColor(accent.copy(alpha: accent.alpha * Self.tint) ?? accent)
                    cg.fill(box)
                    cg.setStrokeColor(accent)
                    cg.setLineWidth(Self.line)
                    cg.stroke(box.insetBy(dx: Self.line / 2, dy: Self.line / 2))
                }
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// The label at the pointer of a drag; it alone is drawn again as the pointer moves. `corner` is the tree's place in
/// the room that the label covers.
private struct NTreeGhost: View {
    let text: String
    let pointer: NTreePointer
    var corner = CGPoint.zero

    var body: some View {
        NDragGhost(text: text, x: corner.x + pointer.spot.x, y: corner.y + pointer.spot.y)
    }
}

/// Shows the label over all of the window, as a panel around the tree would cut it off: sent up to the view with
/// `.nibtreePopovers()`. Without one it is drawn in the tree.
struct NTreeGhostMark: View {
    let text: String
    let pointer: NTreePointer
    @Environment(\.nibtreeFloats) private var floats

    var body: some View {
        if floats {
            let (text, pointer) = (text, pointer)
            let shown: @MainActor (CGRect) -> AnyView = {
                AnyView(NTreeGhost(text: text, pointer: pointer, corner: $0.origin))
            }
            Color.clear
                .allowsHitTesting(false)
                .accessibilityHidden(true)
                .anchorPreference(key: NPopoverFloats.self, value: .bounds) { anchor in
                    [NPopoverFloat(id: ObjectIdentifier(pointer), anchor: anchor, look: nil, panel: shown)]
                }
        } else {
            NTreeGhost(text: text, pointer: pointer)
        }
    }
}

/// The web `Tree`'s exported functions: keep one next to the tree's state and hand it to `NTree.control(_:)`. Points
/// are in the window's content, from its top left, like the web's viewport points.
@MainActor
public final class NTreeControl {
    weak var region: NListRegionCore?
    weak var dragger: NTreeDragger?
    /// Holds the AppKit view over the tree, which knows where the tree stands in the window.
    weak var over: NListCore?

    public init() {}

    /// Gives the tree the keyboard, such as after a dialog it opened closes.
    public func focus() {
        region?.takeFocus?()
    }

    /// A drag from outside the tree (files from the Finder) is at this point.
    public func dragFromOutside(x: Double, y: Double, ids: [String]) {
        guard let spot = over?.host?.fromWindow(CGPoint(x: x, y: y)) else {
            return
        }
        dragger?.outside(at: spot, ids: ids)
    }

    /// The same with a spot from the tree's own top left, as a drop on the tree gives it.
    public func dragFromOutside(at spot: CGPoint, ids: [String]) {
        dragger?.outside(at: spot, ids: ids)
    }

    /// It was dropped: the place it goes to, nil for nowhere.
    public func endOutsideDrag() -> NTreeDropPlace? {
        dragger?.endOutside()
    }

    /// It left the tree, or something else took it.
    public func cancelOutsideDrag() {
        if dragger?.drag?.outside == true {
            dragger?.cancel()
        }
    }
}

extension NListHostView {
    /// A spot in the window's content, from its top left, as a spot in this view: `inWindow` the other way.
    func fromWindow(_ spot: CGPoint) -> CGPoint? {
        guard let content = window?.contentView else {
            return nil
        }
        let inside = content.isFlipped ? spot : CGPoint(x: spot.x, y: content.bounds.height - spot.y)
        return convert(content.convert(inside, to: nil), from: nil)
    }
}
