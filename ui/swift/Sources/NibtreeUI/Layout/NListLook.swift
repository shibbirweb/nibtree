import NibtreeTokens
import SwiftUI

/// Which item a view in a list's rows draws. A row builder may give several views; they stack, as in the web's block.
struct NListIndex: LayoutValueKey {
    static let defaultValue = -1
}

/// How many rows a view draws, from its `NListIndex` on (`NList.drawing`).
struct NListRun: LayoutValueKey {
    static let defaultValue = 1
}

/// What a list acts on when it changes: the keyboard's focus and the current row.
struct NListWatched: Equatable {
    let focused: Bool
    let current: String?
}

/// One drawn row: its item's place and id.
struct NListSlot: Identifiable {
    let index: Int
    let id: String
}

/// How a list's rows are placed.
struct NListPlan {
    let keys: [String]
    /// The height every row has, or with `measures` the one a row counts as until it is drawn; nil draws every row.
    let rowHeight: CGFloat?
    let measures: Bool
    /// The most the list takes (`height` small to xlarge).
    let cap: CGFloat?
    /// As tall as its parent.
    let fills: Bool

    /// Drawn whole while there are at most this many rows and they fit; a longer virtual list scrolls from the start.
    static let wholeRows = 50

    /// Whether the list needs a scroll view before anything is laid out.
    func startsScrolling(_ spans: NRowSpans) -> Bool {
        guard rowHeight != nil else {
            return false
        }
        return keys.count > Self.wholeRows || cap.map { spans.total > $0 } ?? false
    }

    /// The rows' places before they are laid out; nil when every row has to be drawn first.
    func spans(_ core: NListCore) -> NRowSpans? {
        rowHeight.map { height in
            measures ? core.measured(keys, estimate: height) : .even(count: keys.count, height: height)
        }
    }
}

/// A list's rows in a column, each as wide as the list. All of them, or the ones around those in view, at their own
/// places, in a box as tall as all. While the rows are the whole list (`overflow` set, no scroll view) the box is no
/// taller than the list may be, and `overflow` hears when they do not fit.
struct NListRows: Layout {
    let core: NListCore
    let plan: NListPlan
    /// The first row drawn.
    let first: Int
    let overflow: NOptionListOverflow?

    struct Cache {
        var width: CGFloat??
        var spans = NRowSpans.tops([0])
    }

    func makeCache(subviews: Subviews) -> Cache { Cache() }

    func updateCache(_ cache: inout Cache, subviews: Subviews) {
        cache = Cache()
    }

    private func spans(_ subviews: Subviews, width: CGFloat?, cache: inout Cache) -> NRowSpans {
        if let height = plan.rowHeight, !plan.measures {
            return .even(count: plan.keys.count, height: height)
        }
        if let known = cache.width, known == width {
            return cache.spans
        }
        var heights: [CGFloat] = []
        for subview in subviews {
            let row = subview[NListIndex.self] - first
            guard row >= 0 else {
                continue
            }
            while heights.count <= row {
                heights.append(0)
            }
            heights[row] += subview.sizeThatFits(ProposedViewSize(width: width, height: nil)).height
        }
        let spans = plan.rowHeight.map { core.measured(plan.keys, first: first, heights: heights, estimate: $0) }
            ?? NRowSpans(heights: heights)
        cache.width = .some(width)
        cache.spans = spans
        return spans
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout Cache) -> CGSize {
        let offered = proposal.width.flatMap { $0.isFinite ? $0 : nil }
        let total = spans(subviews, width: offered, cache: &cache).total
        let width = offered ?? subviews.map { $0.sizeThatFits(.unspecified).width }.max() ?? 0
        guard overflow != nil else {
            return CGSize(width: width, height: total)
        }
        if plan.fills, let height = proposal.height, height.isFinite {
            return CGSize(width: width, height: height)
        }
        return CGSize(width: width, height: min(total, plan.cap ?? total))
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout Cache) {
        let spans = spans(subviews, width: bounds.width, cache: &cache)
        core.spans = spans
        if let overflow, plan.fills || plan.cap != nil, spans.total > bounds.height + 0.5 {
            overflow.report()
        }
        let height = plan.measures ? nil : plan.rowHeight
        var last = -1
        var y: CGFloat = 0
        for subview in subviews {
            let index = subview[NListIndex.self]
            guard index >= 0 else {
                continue
            }
            if index != last {
                last = index
                y = spans.top(index)
            }
            let offer = ProposedViewSize(
                width: bounds.width, height: height.map { $0 * CGFloat(subview[NListRun.self]) })
            subview.place(at: CGPoint(x: bounds.minX, y: bounds.minY + y), anchor: .topLeading, proposal: offer)
            if height == nil {
                y += subview.sizeThatFits(offer).height
            }
        }
    }
}

/// The scroll view around a list's rows, once they do not fit. A virtual list draws only the rows around those in view.
struct NListScroller<Rows: View>: View {
    let core: NListCore
    let plan: NListPlan
    let onMenu: (@MainActor (CGPoint, CGPoint) -> Void)?
    let rows: (Range<Int>) -> Rows
    @State private var window: Range<Int>
    @State private var total: CGFloat

    init(
        core: NListCore, plan: NListPlan, onMenu: (@MainActor (CGPoint, CGPoint) -> Void)?,
        rows: @escaping (Range<Int>) -> Rows
    ) {
        self.core = core
        self.plan = plan
        self.onMenu = onMenu
        self.rows = rows
        // Enough rows for a first frame; the host view then tells which are in view.
        _window = State(initialValue: core.spans.window(top: 0, height: plan.cap ?? GMViewHeight.xlarge))
        _total = State(initialValue: core.spans.total)
    }

    var body: some View {
        let all = 0..<plan.keys.count
        ScrollView(.vertical) {
            rows(plan.rowHeight == nil ? all : window.clamped(to: all))
                .overlay { NListHost(core: core, scrolls: true, onMenu: onMenu, onSettle: settle) }
        }
        .frame(height: plan.cap.map { min($0, total) })
    }

    private func settle(_ seen: CGRect) {
        let next = core.spans.window(top: seen.minY, height: seen.height)
        if plan.rowHeight != nil, next != window {
            window = next
        }
        if plan.cap != nil, core.spans.total != total {
            total = core.spans.total
        }
    }
}
