import SwiftUI

/// A row whose children give way when it is too narrow, as CSS flex items with `min-width: 0` do: each child that can
/// be narrower loses width in proportion to its content's, the others keep theirs. Children are centered across it.
struct NShrinkRow: Layout {
    let spacing: CGFloat
    var maxWidth: CGFloat = .infinity
    /// Whether words that are not truncated wrap when they get narrower; else (`white-space: nowrap`) they keep their
    /// width.
    var wraps = false
    /// Never reports more than the room on offer, so a clip around it cuts what still does not fit.
    var keepsRoom = false

    /// The sizes for the last room: SwiftUI asks for the size, then places, often with the same offer.
    struct Cache {
        var room: CGFloat?
        var sizes: [CGSize] = []
    }

    func makeCache(subviews: Subviews) -> Cache { Cache() }

    func updateCache(_ cache: inout Cache, subviews: Subviews) {
        cache = Cache()
    }

    /// Each child's width in `room` points, from its own width and the least it can take. What a child cannot give up
    /// is its padding, which CSS leaves out of its share.
    static func widths(natural: [CGFloat], least: [CGFloat], room: CGFloat) -> [CGFloat] {
        let inner = zip(natural, least).map { max(0, $0 - $1) }
        return NCrumbMath.widths(
            basis: natural, inner: inner, least: least, shrink: inner.map { $0 > 0 ? 1 : 0 }, available: room)
    }

    private func gaps(_ count: Int) -> CGFloat { spacing * CGFloat(max(0, count - 1)) }

    private func room(_ proposal: ProposedViewSize) -> CGFloat {
        min(proposal.width ?? .infinity, maxWidth)
    }

    /// A child's own size, with its exact width where SwiftUI rounds it up.
    private func natural(_ subview: LayoutSubview) -> CGSize {
        let size = subview.sizeThatFits(.unspecified)
        guard let exact = subview[NExactWidth.self], exact <= size.width else {
            return size
        }
        return CGSize(width: exact, height: size.height)
    }

    /// The least width a child can take: its own, unless it gets narrower when offered nothing.
    private func least(_ subview: LayoutSubview, natural: CGSize) -> CGFloat {
        let squeezed = subview.sizeThatFits(ProposedViewSize(width: 0, height: nil))
        if !wraps, squeezed.height > natural.height + 0.01 {
            return natural.width
        }
        return min(squeezed.width, natural.width)
    }

    private func sizes(_ subviews: Subviews, room: CGFloat, cache: inout Cache) -> [CGSize] {
        if cache.room == room, cache.sizes.count == subviews.count {
            return cache.sizes
        }
        var sizes = subviews.map { natural($0) }
        let free = room - gaps(sizes.count)
        if sizes.reduce(0, { $0 + $1.width }) > free + 0.01 {
            let least = zip(subviews, sizes).map { self.least($0, natural: $1) }
            let widths = Self.widths(natural: sizes.map(\.width), least: least, room: free)
            for (index, width) in widths.enumerated() where width < sizes[index].width {
                let fitted = subviews[index].sizeThatFits(ProposedViewSize(width: width, height: nil))
                sizes[index] = CGSize(width: width, height: fitted.height)
            }
        }
        cache = Cache(room: room, sizes: sizes)
        return sizes
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout Cache) -> CGSize {
        let room = room(proposal)
        let sizes = sizes(subviews, room: room, cache: &cache)
        let width = sizes.reduce(0) { $0 + $1.width } + gaps(sizes.count)
        return CGSize(width: keepsRoom ? min(width, room) : width, height: sizes.map(\.height).max() ?? 0)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout Cache) {
        var x = bounds.minX
        for (subview, size) in zip(subviews, sizes(subviews, room: room(proposal), cache: &cache)) {
            subview.place(
                at: CGPoint(x: x, y: bounds.minY + (bounds.height - size.height) / 2), anchor: .topLeading,
                proposal: ProposedViewSize(size))
            x += size.width + spacing
        }
    }
}
