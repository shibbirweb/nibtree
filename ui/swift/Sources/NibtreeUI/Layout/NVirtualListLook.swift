import NibtreeTokens
import SwiftUI

/// A virtual list's sizes: how many rows, how tall each is, and the list's own height.
struct NVirtualListLook: Equatable, Sendable {
    let count: Int
    let rowHeight: CGFloat
    /// The set height, whatever the rows need; nil fills the parent.
    let height: CGFloat?

    /// Drawn whole while there are at most this many rows and they fit.
    static let wholeRows = 50

    var spans: NRowSpans { .even(count: count, height: rowHeight) }

    /// Whether the list needs a scroll view before anything is laid out.
    var startsScrolling: Bool {
        count > Self.wholeRows || height.map { spans.total > $0 } ?? false
    }

    /// The height of a list drawn whole: its set one, its parent's, or its rows' when the parent leaves it open.
    func whole(offered: CGFloat?) -> CGFloat {
        if let height {
            return height
        }
        guard let offered, offered.isFinite else {
            return spans.total
        }
        return offered
    }
}

/// What makes a virtual list scroll by itself, when any of it changes.
struct NVirtualListKept: Equatable, Sendable {
    let index: Int?
    let place: NRevealPlace
    let rowHeight: CGFloat
}

/// The drawn rows of a virtual list, each at its own place and as wide as the list, in a box as tall as all rows. While
/// they are the whole list (`overflow` set, no scroll view) the box is the list's, and `overflow` hears when they do
/// not fit. Rows keep their own height, like the web's children of a fixed slot.
struct NVirtualListRows: Layout {
    let look: NVirtualListLook
    let overflow: NOptionListOverflow?

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let offered = proposal.width.flatMap { $0.isFinite ? $0 : nil }
        let width = offered ?? subviews.map { $0.sizeThatFits(.unspecified).width }.max() ?? 0
        return CGSize(
            width: width, height: overflow == nil ? look.spans.total : look.whole(offered: proposal.height))
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let spans = look.spans
        if let overflow, spans.total > bounds.height + 0.5 {
            overflow.report()
        }
        let offer = ProposedViewSize(width: bounds.width, height: nil)
        var last = -1
        var y: CGFloat = 0
        for (position, subview) in subviews.enumerated() {
            let index = subview[NListIndex.self]
            guard index >= 0 else {
                continue
            }
            if index != last {
                last = index
                y = spans.top(index)
            }
            subview.place(at: CGPoint(x: bounds.minX, y: bounds.minY + y), anchor: .topLeading, proposal: offer)
            // A row builder may give several views, which stack: only then is a height needed.
            let next = position + 1
            if next < subviews.count, subviews[next][NListIndex.self] == index {
                y += subview.sizeThatFits(offer).height
            }
        }
    }
}

/// The scroll view around a virtual list's rows: it draws the rows in view and a few more on each side, so fast
/// scrolling does not show gaps.
struct NVirtualListScroller<Rows: View>: View {
    let core: NListCore
    let look: NVirtualListLook
    let rows: (Range<Int>) -> Rows
    @State private var window: Range<Int>

    init(core: NListCore, look: NVirtualListLook, rows: @escaping (Range<Int>) -> Rows) {
        self.core = core
        self.look = look
        self.rows = rows
        // Enough rows for a first frame; the host view then tells which are in view.
        _window = State(initialValue: look.spans.window(top: 0, height: look.height ?? GMViewHeight.xlarge))
    }

    var body: some View {
        ScrollView(.vertical) {
            rows(window.clamped(to: 0..<look.count))
                .overlay { NListHost(core: core, scrolls: true, onSettle: settle) }
        }
        .frame(height: look.height)
    }

    private func settle(_ seen: CGRect) {
        let next = core.spans.window(top: seen.minY, height: seen.height)
        if next != window {
            window = next
        }
    }
}
