import SwiftUI

/// The flexbox subset `NStack` needs: a row or a column with a gap, children aligned on the cross axis (stretch fills
/// it, a child's `NStackAlignSelf` overrides it) and spread on the main axis (start, center, end, or between with the
/// free space shared out between them). It also does the stack's padding (insets), like a CSS box, so a stack costs
/// one SwiftUI view instead of several. Children marked `NStackGrows` share the free main-axis length; a growing
/// stack (`fills`) takes the length it is offered, so it fills what its parent hands it.
struct NStackLayout: Layout {
    var axis: Axis
    var spacing: CGFloat
    var align: NStackAlign
    var justify: NStackJustify
    var insets = EdgeInsets()
    var fills = false
    /// A set height, padding and border included (a toolbar's), or at least `minHeight`; a set `width` likewise.
    var height: CGFloat?
    var minHeight: CGFloat?
    var width: CGFloat?
    /// Never wider than this, whatever is on offer.
    var maxWidth: CGFloat?
    /// Exactly the room on offer: content too long for it goes off the end.
    var boxed = false
    /// Every child that grows may be shorter than its content, as `min-height: 0` lets it.
    var squeezes = false
    /// A column that is a CSS block, not a flexbox: what stands in it like a word keeps its `NInlineRoom`.
    var block = false

    /// In a row short of room the children that can shorten (`NShortens`) give way, as in a toolbar.
    var shortens = false

    private func main(_ size: CGSize) -> CGFloat { axis == .horizontal ? size.width : size.height }
    private func cross(_ size: CGSize) -> CGFloat { axis == .horizontal ? size.height : size.width }

    private func size(main: CGFloat, cross: CGFloat) -> CGSize {
        axis == .horizontal ? CGSize(width: main, height: cross) : CGSize(width: cross, height: main)
    }

    private var horizontalInsets: CGFloat { insets.leading + insets.trailing }
    private var verticalInsets: CGFloat { insets.top + insets.bottom }

    /// The offer minus the padding.
    private func inner(_ proposal: ProposedViewSize) -> ProposedViewSize {
        ProposedViewSize(
            width: proposal.width.map { max(0, $0 - horizontalInsets) },
            height: proposal.height.map { max(0, $0 - verticalInsets) })
    }

    /// Children get the cross size on offer and are free on the main axis, like flex items.
    private func childProposal(_ inner: ProposedViewSize) -> ProposedViewSize {
        axis == .horizontal
            ? ProposedViewSize(width: nil, height: inner.height)
            : ProposedViewSize(width: inner.width, height: nil)
    }

    /// A child's size: SwiftUI's, with the exact width (`NExactWidth`) in place of a rounded-up one on a row, and the
    /// exact height (`NExactHeight`) in a column.
    private func measure(_ subview: LayoutSubview, _ offer: ProposedViewSize) -> CGSize {
        let size = subview.sizeThatFits(offer)
        if axis == .vertical {
            let height = min(size.height, subview[NExactHeight.self] ?? size.height)
            return CGSize(width: size.width, height: height + (block ? subview[NInlineRoom.self] : 0))
        }
        guard let exact = subview[NExactWidth.self], exact <= size.width else {
            return size
        }
        return CGSize(width: exact, height: size.height)
    }

    /// The children's sizes for the last offer: SwiftUI asks for the size, then places, often with the same offer.
    struct Cache {
        var offer: ProposedViewSize?
        var sizes: [CGSize] = []
    }

    func makeCache(subviews: Subviews) -> Cache { Cache() }

    func updateCache(_ cache: inout Cache, subviews: Subviews) {
        cache = Cache()
    }

    private func sizes(_ inner: ProposedViewSize, _ subviews: Subviews, _ cache: inout Cache) -> [CGSize] {
        let offer = childProposal(inner)
        if cache.offer == offer, cache.sizes.count == subviews.count {
            return cache.sizes
        }
        let sizes = subviews.map { subview in
            fitted(subview, offer, align: subview[NStackAlignSelf.self] ?? align)
        }
        cache = Cache(offer: offer, sizes: sizes)
        return sizes
    }

    /// A child that is not stretched is as wide as its content, up to the room on offer (CSS fit-content): measured
    /// with no cross size first, and again within the room only when the content is wider. A stretched child gets the
    /// room, which a stack fills like a CSS block. A text that wraps takes all of a column's room, however short its
    /// lines are.
    private func fitted(_ subview: LayoutSubview, _ offer: ProposedViewSize, align: NStackAlign) -> CGSize {
        let room = axis == .horizontal ? offer.height : offer.width
        guard align != .stretch, let room else {
            return measure(subview, offer)
        }
        let free = axis == .horizontal
            ? ProposedViewSize(width: offer.width, height: nil)
            : ProposedViewSize(width: nil, height: offer.height)
        let natural = measure(subview, free)
        if cross(natural) <= room {
            return natural
        }
        let fitted = measure(subview, offer)
        return axis == .vertical ? CGSize(width: max(fitted.width, room), height: fitted.height) : fitted
    }

    /// The room each child keeps before itself (`NStackMargin`), the first child's from its own rule.
    private func margins(_ subviews: Subviews) -> [CGFloat] {
        subviews.indices.map { index in
            subviews[index][NStackMargin.self].map { index == 0 ? $0.first : $0.other } ?? 0
        }
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout Cache) -> CGSize {
        if boxed, let width = proposal.width, let height = proposal.height, width.isFinite, height.isFinite {
            return CGSize(width: width, height: height)
        }
        let size = flexSize(proposal: set(proposal), subviews: subviews, cache: &cache)
        return CGSize(
            width: width ?? size.width, height: height ?? max(size.height, minHeight ?? size.height))
    }

    /// The offer with the set width and height in place of the parent's.
    private func set(_ proposal: ProposedViewSize) -> ProposedViewSize {
        ProposedViewSize(
            width: width ?? proposal.width.map { min($0, maxWidth ?? $0) }, height: height ?? proposal.height)
    }

    private func flexSize(proposal: ProposedViewSize, subviews: Subviews, cache: inout Cache) -> CGSize {
        let inner = inner(proposal)
        let sizes = sizes(inner, subviews, &cache)
        let gaps = spacing * CGFloat(max(0, sizes.count - 1)) + margins(subviews).reduce(0, +)
        var content = sizes.reduce(0) { $0 + main($1) } + gaps
        let offered = axis == .horizontal ? inner.width : inner.height
        if let offered, content > offered {
            // A child that scrolls does not push the stack past its room, nor does one that grows in a row, which
            // starts from nothing there: a long text in it is cut.
            for (subview, size) in zip(subviews, sizes)
            where subview[NStackShrinks.self] || (axis == .horizontal && subview[NStackGrows.self]) {
                content -= main(size)
            }
            if shortens {
                let flexible = zip(subviews, sizes).reduce(CGFloat(0)) { $0 + ($1.0[NShortens.self] ? main($1.1) : 0) }
                content = max(offered, content - flexible)
            }
        }
        // Spreading out or centering needs the whole offered length, like a flex container.
        let spreads = justify != .start || subviews.contains { $0[NStackGrows.self] }
        let mainSize = spreads ? max(content, offered ?? content) : content
        let offeredCross = axis == .horizontal ? inner.height : inner.width
        let largest = sizes.map(cross).max() ?? 0
        let crossSize = align == .stretch ? max(largest, offeredCross ?? largest) : largest
        let content2D = size(main: mainSize, cross: crossSize)
        let natural = CGSize(width: content2D.width + horizontalInsets, height: content2D.height + verticalInsets)
        // As wide as offered, like a CSS block (its parent offers a child it does not stretch only its content's
        // width); as high as the content unless it grows.
        guard fills else {
            return CGSize(width: max(natural.width, proposal.width ?? natural.width), height: natural.height)
        }
        return CGSize(
            width: max(natural.width, proposal.width ?? natural.width),
            height: max(natural.height, proposal.height ?? natural.height))
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout Cache) {
        let box = CGRect(
            x: bounds.minX + insets.leading, y: bounds.minY + insets.top,
            width: max(0, bounds.width - horizontalInsets), height: max(0, bounds.height - verticalInsets))
        let crossBounds = cross(box.size)
        let grows = subviews.map { $0[NStackGrows.self] }
        var sizes = sizes(inner(set(proposal)), subviews, &cache)
        let margins = margins(subviews)
        let gaps = spacing * CGFloat(max(0, sizes.count - 1)) + margins.reduce(0, +)
        if shortens {
            let widths = Self.shortened(
                sizes.map(main), shortens: subviews.map { $0[NShortens.self] }, room: main(box.size) - gaps)
            sizes = zip(sizes, widths).map { size(main: $1, cross: cross($0)) }
        }
        let growing = grows.filter { $0 }.count
        if growing > 0 {
            // flex: 1 1 0: growing children start from nothing and share what the others leave.
            let fixed = zip(sizes, grows).reduce(0) { $0 + ($1.1 ? 0 : main($1.0)) }
            // Scrolling children give way only when the content does not fit.
            let short = sizes.reduce(gaps) { $0 + main($1) } > main(box.size) + 0.01
            let shrinks = subviews.map { short && (squeezes || $0[NStackShrinks.self]) }
            let shares = shares(
                free: max(0, main(box.size) - fixed - gaps), sizes: sizes, grows: grows, shrinks: shrinks)
            sizes = zip(sizes, shares).map { child, share in
                share.map { size(main: $0, cross: cross(child)) } ?? child
            }
        }
        let used = sizes.reduce(0) { $0 + main($1) } + gaps
        let free = max(0, main(box.size) - used)
        var position: CGFloat
        var extra: CGFloat = 0
        switch justify {
        case .start: position = 0
        case .center: position = free / 2
        case .end: position = free
        case .between:
            position = 0
            extra = sizes.count > 1 ? free / CGFloat(sizes.count - 1) : 0
        }
        let origin = axis == .horizontal ? box.minX : box.minY
        let crossOrigin = axis == .horizontal ? box.minY : box.minX
        for (index, (subview, childSize)) in zip(subviews, sizes).enumerated() {
            position += margins[index]
            let align = subview[NStackAlignSelf.self] ?? align
            let childCross = align == .stretch ? crossBounds : min(cross(childSize), crossBounds)
            let crossOffset: CGFloat
            switch align {
            case .start, .stretch: crossOffset = 0
            case .center: crossOffset = (crossBounds - childCross) / 2
            case .end: crossOffset = crossBounds - childCross
            }
            // Exact, fractions kept: text draws with Core Text at the same fractional spot as WebKit.
            let along = origin + position
            let point = axis == .horizontal
                ? CGPoint(x: along, y: crossOrigin + crossOffset)
                : CGPoint(x: crossOrigin + crossOffset, y: along)
            let placed = ProposedViewSize(size(main: main(childSize), cross: childCross))
            subview.place(at: point, anchor: .topLeading, proposal: placed)
            position += main(childSize) + spacing + extra
        }
    }

    /// The lengths in `room`: what is too much comes off the ones that shorten, in proportion to their own.
    static func shortened(_ lengths: [CGFloat], shortens: [Bool], room: CGFloat) -> [CGFloat] {
        let over = lengths.reduce(0, +) - room
        let flexible = zip(lengths, shortens).reduce(0) { $0 + ($1.1 ? $1.0 : 0) }
        guard over > 0.01, flexible > 0 else {
            return lengths
        }
        let kept = max(0, flexible - over) / flexible
        return zip(lengths, shortens).map { $1 ? $0 * kept : $0 }
    }

    /// Each growing child's length: an even share of `free`, but never less than a column child's content (CSS's
    /// `min-height: auto`) unless it `shrinks`, whose extra comes out of the others' shares. A row's children may
    /// shrink below their measured width (they wrap or cut their words), so a row shares evenly.
    private func shares(free: CGFloat, sizes: [CGSize], grows: [Bool], shrinks: [Bool]) -> [CGFloat?] {
        var shares: [CGFloat?] = grows.map { _ in nil }
        var open = grows.indices.filter { grows[$0] }
        var left = free
        while !open.isEmpty {
            let share = left / CGFloat(open.count)
            let tall = axis == .vertical ? open.filter { !shrinks[$0] && main(sizes[$0]) > share } : []
            if tall.isEmpty {
                open.forEach { shares[$0] = share }
                break
            }
            for index in tall {
                shares[index] = main(sizes[index])
                left = max(0, left - main(sizes[index]))
            }
            open.removeAll { tall.contains($0) }
        }
        return shares
    }
}
