import SwiftUI

/// A long list that draws only the rows in view, for thousands of rows of one fixed height: the Swift side of ui/web
/// `VirtualList` (docs/components/VirtualList.md). `row` draws an item from the item and its index, as wide as the
/// list; give it the height of `rowHeight`, as a row does not stretch to it. The list has no selection and no keys of
/// its own: use `NList(virtual:)` for those.
///
/// `keepInView` scrolls a row into view when it changes, like a keyboard selection; with `reveal: .center` a row out of
/// view lands in the middle, and one in view stays where it is. The list fills its parent, or has a set `height`
/// however few its rows are. `.auto`, which the web does not have, counts as `.fill`.
///
/// Where the web hands out its scrolling element (`element`), keep an `NVirtualListControl` and pass it to
/// `control(_:)`.
///
/// A short list is one layout, drawn in a scroll view only once its rows do not fit (a scroll view is an AppKit view
/// and costs many times the rows); a longer one scrolls from the start.
public struct NVirtualList<Item, Row: View>: View {
    private let items: [Item]
    private let label: String
    private let look: NVirtualListLook
    private let kept: NVirtualListKept
    private let row: (Item, Int) -> Row
    private var controller: NVirtualListControl?
    @State private var core = NListCore()
    /// The list scrolled once: it keeps its scroll view, and its place, when it gets shorter.
    @State private var scrolls = false

    public init(
        items: [Item], rowHeight: NRowHeight = .normal, label: String, keepInView: Int? = nil,
        reveal: NRevealPlace = .nearest, height: NViewHeight = .fill,
        @ViewBuilder row: @escaping (Item, Int) -> Row
    ) {
        self.items = items
        self.label = label
        look = NVirtualListLook(count: items.count, rowHeight: rowHeight.points, height: height.points)
        kept = NVirtualListKept(index: keepInView, place: reveal, rowHeight: rowHeight.points)
        self.row = row
    }

    /// The list with its scrolling in `control`.
    public func control(_ control: NVirtualListControl) -> Self {
        var list = self
        list.controller = control
        return list
    }

    public var body: some View {
        let core = wired()
        return content(core)
            .onChange(of: kept, initial: true) { _, now in
                if now.index != nil {
                    // The row to show is read once the change is laid out: it may have changed again.
                    core.reveal(now.place) { [weak core] in core?.current }
                }
            }
            .layoutValue(key: NStackGrows.self, value: look.height == nil)
            .layoutValue(key: NStackShrinks.self, value: look.height == nil)
            .accessibilityElement(children: .contain)
            .accessibilityLabel(label)
    }

    /// The list's core with this body's rows and the row to keep in view.
    private func wired() -> NListCore {
        core.spans = look.spans
        core.current = kept.index
        core.centersHidden = true
        controller?.core = core
        return core
    }

    @ViewBuilder
    private func content(_ core: NListCore) -> some View {
        if scrolls || look.startsScrolling {
            NVirtualListScroller(core: core, look: look) { shown in
                rows(shown, overflow: nil)
            }
            .onAppear { scrolls = true }
        } else {
            rows(0..<items.count, overflow: NOptionListOverflow(scrolls: $scrolls))
                .clipped()
        }
    }

    private func rows(_ shown: Range<Int>, overflow: NOptionListOverflow?) -> some View {
        NVirtualListRows(look: look, overflow: overflow) {
            ForEach(shown, id: \.self) { index in
                row(items[index], index)
                    .layoutValue(key: NListIndex.self, value: index)
            }
        }
    }
}

/// Scrolls an `NVirtualList` from outside, for what the web does with the list's `element`: keep one next to the list's
/// state and hand it to `NVirtualList.control(_:)`. A list whose rows all fit has nothing to scroll.
@MainActor
public final class NVirtualListControl {
    weak var core: NListCore?

    public init() {}

    /// The part of the rows in view, from the first row's top; nil while the list does not scroll.
    public var seen: CGRect? { core?.host?.seen }

    /// Scrolls to `top` points below the first row's top, or as near as the rows go.
    public func scroll(to top: CGFloat) {
        core?.host?.scroll(to: top)
    }

    /// Scrolls a row into view after the app changed the items: the least needed, or to the middle when it is hidden.
    public func reveal(_ index: Int, place: NRevealPlace = .nearest) {
        // The change is laid out by the next frame.
        core?.reveal(place, after: 1 / 60) { index }
    }
}
