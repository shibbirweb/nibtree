import SwiftUI

/// A list region's children in a column, like a CSS block: each as wide as the region and as tall as it likes, with
/// `padding` above the first and under the last. While they are the whole region (`overflow` set, no scroll view) it
/// takes the height on offer, and `overflow` hears when they do not fit.
struct NListRegionRows: Layout {
    let padding: CGFloat
    let overflow: NOptionListOverflow?

    struct Cache {
        var width: CGFloat??
        /// Each child's height, and the room above it (a sidebar section's margin).
        var heights: [CGFloat] = []
        var margins: [CGFloat] = []
    }

    func makeCache(subviews: Subviews) -> Cache { Cache() }

    func updateCache(_ cache: inout Cache, subviews: Subviews) {
        cache = Cache()
    }

    /// Measures the children for this width, once; returns the height of all of them, the padding included.
    private func measure(_ subviews: Subviews, width: CGFloat?, cache: inout Cache) -> CGFloat {
        if cache.width != .some(width) {
            let offer = ProposedViewSize(width: width, height: nil)
            cache.width = .some(width)
            cache.heights = subviews.map { $0.sizeThatFits(offer).height }
            cache.margins = subviews.indices.map { index in
                subviews[index][NStackMargin.self].map { index == 0 ? $0.first : $0.other } ?? 0
            }
        }
        return cache.heights.reduce(0, +) + cache.margins.reduce(0, +) + 2 * padding
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout Cache) -> CGSize {
        let offered = proposal.width.flatMap { $0.isFinite ? $0 : nil }
        let total = measure(subviews, width: offered, cache: &cache)
        let width = offered ?? subviews.map { $0.sizeThatFits(.unspecified).width }.max() ?? 0
        if overflow != nil, let height = proposal.height, height.isFinite {
            return CGSize(width: width, height: height)
        }
        return CGSize(width: width, height: total)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout Cache) {
        let total = measure(subviews, width: bounds.width, cache: &cache)
        if let overflow, total > bounds.height + 0.5 {
            overflow.report()
        }
        var y = bounds.minY + padding
        for (index, subview) in subviews.enumerated() {
            y += cache.margins[index]
            let height = cache.heights[index]
            subview.place(
                at: CGPoint(x: bounds.minX, y: y), anchor: .topLeading,
                proposal: ProposedViewSize(width: bounds.width, height: height))
            y += height
        }
    }
}

/// What a list region keeps between its bodies without redrawing for it. The rows inside find it in the environment
/// (`nibtreeRegion`) and give the region the keyboard when they are clicked.
final class NListRegionCore: @unchecked Sendable {
    var takeFocus: (@MainActor () -> Void)?
    var activeId: String?
    /// Scrolls to a row by its id, the least it takes; set once the region scrolls.
    var show: (@MainActor (String) -> Void)?

    /// Scrolls to the active row, as it is now.
    @MainActor
    func showActive() {
        if let activeId {
            show?(activeId)
        }
    }
}

/// The web `ListRegion`'s `focus()` and `reveal()`: keep one next to the region's state and hand it to
/// `NListRegion.control(_:)`.
@MainActor
public final class NListRegionControl {
    weak var core: NListRegionCore?

    public init() {}

    /// Gives the region the keyboard, such as after a click on something beside it.
    public func focus() {
        core?.takeFocus?()
    }

    /// Scrolls the active row into view, after the keys moved it: the least needed.
    public func reveal() {
        // The change is laid out by the next frame, and `activeId` is the new one by then.
        DispatchQueue.main.asyncAfter(deadline: .now() + 1 / 60) { [weak core = self.core] in
            MainActor.assumeIsolated { core?.showActive() }
        }
    }
}

private struct NRegionKey: EnvironmentKey {
    static let defaultValue: NListRegionCore? = nil
}

private struct NRegionFocusedKey: EnvironmentKey {
    static let defaultValue: NListRegionRole? = nil
}

extension EnvironmentValues {
    /// The list region a row sits in, if any.
    var nibtreeRegion: NListRegionCore? {
        get { self[NRegionKey.self] }
        set { self[NRegionKey.self] = newValue }
    }

    /// The role of the list region around a row while the region, or something in it, has the keyboard.
    var nibtreeRegionFocused: NListRegionRole? {
        get { self[NRegionFocusedKey.self] }
        set { self[NRegionFocusedKey.self] = newValue }
    }
}

extension View {
    /// The room between two sections of an `NListRegion`, above the first row of the second one. It belongs to neither:
    /// nothing in it lights up, and a click there gives the region the keyboard.
    ///
    /// It also makes the row one view, which a lazy region needs: SwiftUI builds every row whose body is a `switch` or
    /// an `if` only to count its views, all of a long list with each change.
    public func roomAbove(_ room: NSpacing) -> some View {
        VStack(alignment: .leading, spacing: 0) { self }
            .padding(.top, room.points)
    }
}

/// Around a lazy region's scroll view. A stack asks its children how tall they would like to be, and to answer that a
/// scroll view makes every row, again with each change. This one takes the height on offer and asks nothing.
struct NLazyRegionFrame: Layout {
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let known = { (length: CGFloat?) in length.flatMap { $0.isFinite ? $0 : nil } ?? 0 }
        return CGSize(width: known(proposal.width), height: known(proposal.height))
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        subviews.first?.place(at: bounds.origin, anchor: .topLeading, proposal: ProposedViewSize(bounds.size))
    }
}
