import NibtreeTokens
import SwiftUI

/// The line a view draws along its own bottom edge, like a CSS `border-bottom`. A list box drops its last child's: it
/// lays that child out with the line just outside the box, where it is cut off.
enum NEndLine: LayoutValueKey {
    static let defaultValue = Kind.none

    enum Kind {
        /// No line.
        case none
        /// The line adds its point to the view's height (a stack's).
        case added
        /// The line may be inside a set height (a row's): the view adds a point when offered the height `outside`.
        case inside
    }

    static let height: CGFloat = 1
    /// The height a box offers its last child to ask for its line outside: no real view is this tall.
    static let outside: CGFloat = 1_048_576
}

/// A list box's sizes, border included, from ListBox.svelte's `.list-box` and `.tall` rules.
struct NListBoxLook: Sendable {
    /// The box's `1px solid` border.
    static let border: CGFloat = 1

    /// The most it takes before its rows scroll; nil for no limit.
    let most: CGFloat?
    /// The least it takes: its two borders when it keeps no room.
    let least: CGFloat

    init(most: CGFloat?, least: CGFloat?) {
        self.most = most
        self.least = least ?? 2 * NListBoxLook.border
    }

    /// The least height inside the border.
    var leastInside: CGFloat { max(0, least - 2 * NListBoxLook.border) }

    /// The box's height around rows this tall: `min-height` wins over `max-height`, and a parent with less room gets
    /// a shorter box, as its rows scroll.
    func height(rows: CGFloat, offered: CGFloat?) -> CGFloat {
        let natural = max(least, min(rows + 2 * NListBoxLook.border, most ?? .infinity))
        guard let offered, offered.isFinite else {
            return natural
        }
        return max(least, min(natural, offered))
    }
}

/// The box itself, behind its rows: the editor background in a rounded border.
struct NListBoxFace: View {
    var body: some View {
        Canvas(opaque: false, rendersAsynchronously: false) { context, size in
            MainActor.assumeIsolated {
                let palette = context.environment.nibtreePalette
                context.withCGContext { cg in
                    NOptionListLook.drawBox(
                        box: CGRect(origin: .zero, size: size), fill: .editorBg, focused: false, palette: palette,
                        in: cg)
                }
            }
        }
    }
}

/// The box inside its border, where its rows show (`overflow` cuts at the padding box, rounded with the border).
struct NListBoxInside: Shape {
    func path(in rect: CGRect) -> Path {
        let border = NListBoxLook.border
        return Path(
            roundedRect: rect.insetBy(dx: border, dy: border), cornerRadius: GMRadius.control - border,
            style: .circular)
    }
}

/// A list box's children in a column, each as wide as the box; the ones that grow share the room that is left.
struct NListBoxRows: Layout {
    enum Part {
        /// The children in the box's border, no scroll view; the overflow hears when they do not fit.
        case whole(NOptionListOverflow)
        /// The box around the scroll view, its only child.
        case frame
        /// The children in the scroll view, as tall as they are.
        case scrolled
    }

    let look: NListBoxLook
    let part: Part

    struct Cache {
        var width: CGFloat??
        var heights: [CGFloat] = []
        /// The height of all children, without the last one's line.
        var total: CGFloat = 0
    }

    func makeCache(subviews: Subviews) -> Cache { Cache() }

    func updateCache(_ cache: inout Cache, subviews: Subviews) {
        cache = Cache()
    }

    private var inset: CGFloat {
        if case .scrolled = part { 0 } else { NListBoxLook.border }
    }

    /// The height a child is offered: its own, or the last one's with its line outside.
    private func offer(_ index: Int, in subviews: Subviews) -> CGFloat? {
        index == subviews.count - 1 && subviews[index][NEndLine.self] == .inside ? NEndLine.outside : nil
    }

    /// Measures the children for this width, once.
    private func measure(_ subviews: Subviews, width: CGFloat?, cache: inout Cache) {
        guard cache.width != .some(width) else {
            return
        }
        cache.width = .some(width)
        cache.heights = subviews.indices.map { index in
            subviews[index].sizeThatFits(ProposedViewSize(width: width, height: offer(index, in: subviews))).height
        }
        let line = subviews.last.map { $0[NEndLine.self] == .none ? 0 : NEndLine.height } ?? 0
        cache.total = cache.heights.reduce(0, +) - line
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout Cache) -> CGSize {
        let offered = proposal.width.flatMap { $0.isFinite ? $0 : nil }
        measure(subviews, width: offered.map { max(0, $0 - 2 * inset) }, cache: &cache)
        let width = offered ?? (subviews.map { $0.sizeThatFits(.unspecified).width }.max() ?? 0) + 2 * inset
        if case .scrolled = part {
            return CGSize(width: width, height: max(cache.total, look.leastInside))
        }
        return CGSize(width: width, height: look.height(rows: cache.total, offered: proposal.height))
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout Cache) {
        let inside = bounds.insetBy(dx: inset, dy: inset)
        if case .frame = part {
            subviews.first?.place(at: inside.origin, anchor: .topLeading, proposal: ProposedViewSize(inside.size))
            return
        }
        measure(subviews, width: inside.width, cache: &cache)
        if case .whole(let overflow) = part, cache.total > inside.height + 0.5 {
            overflow.report()
        }
        let growing = subviews.filter { $0[NStackGrows.self] }.count
        let share = growing > 0 ? max(0, inside.height - cache.total) / CGFloat(growing) : 0
        var y = inside.minY
        for (index, subview) in subviews.enumerated() {
            let height = cache.heights[index] + (subview[NStackGrows.self] ? share : 0)
            subview.place(
                at: CGPoint(x: inside.minX, y: y), anchor: .topLeading,
                proposal: ProposedViewSize(width: inside.width, height: offer(index, in: subviews) ?? height))
            y += height
        }
    }
}
