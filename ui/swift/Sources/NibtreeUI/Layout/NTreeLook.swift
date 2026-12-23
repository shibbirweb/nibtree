import AppKit
import NibtreeTokens
import SwiftUI

/// Where the layout put a tree and its list of rows, in the tree's own space.
final class NTreePlaced: @unchecked Sendable {
    var size = CGSize.zero
    var list = CGRect.zero
}

/// Tree.svelte's `.tree`: the empty message, when there is one, above the list, with the token padding over and under
/// them. It takes the height on offer, else its content's; a list with a set height keeps it.
struct NTreeFrame: Layout {
    /// The list's set height; nil gives it the room that is left.
    let listHeight: CGFloat?
    let placed: NTreePlaced

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let offered = proposal.width.flatMap { $0.isFinite ? $0 : nil }
        let width = offered ?? subviews.map { $0.sizeThatFits(.unspecified).width }.max() ?? 0
        if let height = proposal.height, height.isFinite {
            return CGSize(width: width, height: height)
        }
        let offer = ProposedViewSize(width: width, height: nil)
        let content = subviews.reduce(0) { $0 + $1.sizeThatFits(offer).height }
        return CGSize(width: width, height: content + 2 * GMTreeTokens.paddingY)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var y = bounds.minY + GMTreeTokens.paddingY
        for message in subviews.dropLast() {
            let offer = ProposedViewSize(width: bounds.width, height: nil)
            message.place(at: CGPoint(x: bounds.minX, y: y), anchor: .topLeading, proposal: offer)
            y += message.sizeThatFits(offer).height
        }
        let height = listHeight ?? max(0, bounds.maxY - GMTreeTokens.paddingY - y)
        placed.size = bounds.size
        placed.list = CGRect(x: 0, y: y - bounds.minY, width: bounds.width, height: height)
        subviews.last?.place(
            at: CGPoint(x: bounds.minX, y: y), anchor: .topLeading,
            proposal: ProposedViewSize(width: bounds.width, height: height))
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

/// The label at the pointer of a drag; it alone is drawn again as the pointer moves.
struct NTreeGhost: View {
    let text: String
    let pointer: NTreePointer

    var body: some View {
        NDragGhost(text: text, x: pointer.spot.x, y: pointer.spot.y)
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
