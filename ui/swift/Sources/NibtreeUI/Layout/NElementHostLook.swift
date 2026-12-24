import SwiftUI

/// The box rules of `NElementHost`: ElementHost.svelte's `fill`, `stretch` and `hidden` classes.
struct NElementHostBox: Equatable, Sendable {
    let fill: NElementHostFill
    let stretch: Bool
    let hidden: Bool

    /// The box's size for an offer. `content` measures what is inside, and is called only when that counts.
    func size(offer: ProposedViewSize, content: () -> CGSize) -> CGSize {
        if hidden {
            return .zero
        }
        if let width = offer.width, let height = height(offer: offer) {
            return CGSize(width: width, height: height)
        }
        if fill == .cover {
            return offer.replacingUnspecifiedDimensions(by: .zero)
        }
        let inside = content()
        return CGSize(width: offer.width ?? inside.width, height: height(offer: offer) ?? inside.height)
    }

    /// The height that does not depend on what is inside, or nil when it does.
    private func height(offer: ProposedViewSize) -> CGFloat? {
        switch fill {
        case .cover: offer.height ?? 0
        // In a column (a width and no height on offer) `flex: 1 1 0` with `min-height: 0` starts from nothing; in a
        // row the content's height counts.
        case .grow: offer.height ?? (offer.width == nil ? nil : 0)
        // Stretched children start from nothing too, so only the room on offer gives them a height.
        case .none: stretch ? offer.height ?? 0 : nil
        }
    }

    /// Each child's height in the box: an even share when they stretch, its own otherwise.
    func heights(natural: [CGFloat], in height: CGFloat) -> [CGFloat] {
        stretch ? natural.map { _ in height / CGFloat(natural.count) } : natural
    }
}

/// What a subview of a host is to the host's layout.
enum NElementHostPart: Sendable {
    /// In the flow: one below the other, as wide as the box.
    case content
    /// The background, the app's element, and a host with `cover`: over the whole box, taking no room.
    case surface, element, cover
    /// A hidden host: takes no room and no share.
    case gone
}

struct NElementHostPartKey: LayoutValueKey {
    static let defaultValue = NElementHostPart.content
}

/// Lays a host's content out as a column from the top, like CSS blocks, with the background and the element over the
/// whole box behind it.
struct NElementHostLayout: Layout {
    let box: NElementHostBox

    /// The content's sizes at the last width: SwiftUI asks for the size, then places, often with the same offer.
    struct Cache {
        var width: CGFloat?
        var sizes: [CGSize]?
    }

    func makeCache(subviews: Subviews) -> Cache { Cache() }

    func updateCache(_ cache: inout Cache, subviews: Subviews) {
        cache = Cache()
    }

    private func flow(_ subviews: Subviews) -> [LayoutSubview] {
        subviews.filter { $0[NElementHostPartKey.self] == .content }
    }

    private func sizes(_ flow: [LayoutSubview], width: CGFloat?, cache: inout Cache) -> [CGSize] {
        if let sizes = cache.sizes, cache.width == width {
            return sizes
        }
        let sizes = flow.map { $0.sizeThatFits(ProposedViewSize(width: width, height: nil)) }
        cache = Cache(width: width, sizes: sizes)
        return sizes
    }

    /// The size of what is inside: the children in the flow, or the app's views when they reach further.
    private func content(_ subviews: Subviews, width: CGFloat?, cache: inout Cache) -> CGSize {
        let sizes = sizes(flow(subviews), width: width, cache: &cache)
        let element = subviews.first { $0[NElementHostPartKey.self] == .element }
        let mounted = element?.sizeThatFits(.unspecified) ?? .zero
        let widest = sizes.map(\.width).max() ?? 0
        let height = box.stretch ? 0 : max(mounted.height, sizes.reduce(0) { $0 + $1.height })
        return CGSize(width: max(mounted.width, widest), height: height)
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout Cache) -> CGSize {
        box.size(offer: proposal) { content(subviews, width: proposal.width, cache: &cache) }
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout Cache) {
        if box.hidden {
            // The element keeps the size of what is mounted: a parked terminal must not be resized to nothing.
            for subview in subviews where subview[NElementHostPartKey.self] == .element {
                subview.place(at: bounds.origin, anchor: .topLeading, proposal: .unspecified)
            }
            return
        }
        for subview in subviews {
            switch subview[NElementHostPartKey.self] {
            case .surface, .element, .cover:
                subview.place(at: bounds.origin, anchor: .topLeading, proposal: ProposedViewSize(bounds.size))
            case .content, .gone:
                continue
            }
        }
        let flow = flow(subviews)
        // Stretched children are not measured: their own height does not count.
        let natural =
            box.stretch
            ? flow.map { _ in CGFloat.zero } : sizes(flow, width: bounds.width, cache: &cache).map(\.height)
        var top = bounds.minY
        for (subview, height) in zip(flow, box.heights(natural: natural, in: bounds.height)) {
            subview.place(
                at: CGPoint(x: bounds.minX, y: top), anchor: .topLeading,
                proposal: ProposedViewSize(width: bounds.width, height: height))
            top += height
        }
    }
}

/// The host's `clip` and its accessible name.
struct NElementHostChrome: ViewModifier {
    let clip: Bool
    let label: String?

    func body(content: Content) -> some View {
        if let label, !label.isEmpty {
            clipped(content)
                .accessibilityElement(children: .contain)
                .accessibilityLabel(label)
        } else {
            clipped(content)
        }
    }

    @ViewBuilder
    private func clipped(_ content: Content) -> some View {
        if clip {
            // The shape also keeps clicks off what is cut away.
            content.clipped().contentShape(Rectangle())
        } else {
            content
        }
    }
}

/// What the host tells the stack or the host it sits in. A hidden one keeps the same view, with other values.
struct NElementHostPlace: ViewModifier {
    let box: NElementHostBox

    private var part: NElementHostPart {
        if box.hidden {
            return .gone
        }
        return box.fill == .cover ? .cover : .content
    }

    func body(content: Content) -> some View {
        if box.fill == .grow {
            content
                .layoutValue(key: NStackGrows.self, value: !box.hidden)
                .layoutValue(key: NStackShrinks.self, value: !box.hidden)
                .layoutValue(key: NElementHostPartKey.self, value: part)
        } else {
            content.layoutValue(key: NElementHostPartKey.self, value: part)
        }
    }
}
