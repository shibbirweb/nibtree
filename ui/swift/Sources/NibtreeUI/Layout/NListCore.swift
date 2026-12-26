import AppKit
import SwiftUI

/// What a list keeps between its bodies without redrawing for it: where its rows are, the rows' measured heights, the
/// row a range starts from, and its scroll. The rows inside find it in the environment (`nibtreeList`), so they light
/// up under the pointer, take the strong selected color while the list has the keyboard, and hand it their clicks.
final class NListCore: @unchecked Sendable {
    /// The rows' own coordinate space: a click's spot in it tells the row.
    static let space = "nibtree-list"

    var spans = NRowSpans.tops([0])
    /// The last row selected without Shift.
    var anchor: String?
    /// A field that keeps the focus drives the list, so its selected row always shows the strong color.
    var driven = false
    /// The current row's index, kept in view while it opens (`measure`).
    var current: Int?
    var follow = false
    /// `center` moves only a row that is out of view (`NVirtualList`).
    var centersHidden = false
    var press: (@MainActor (CGPoint) -> Void)?
    var fieldKey: (@MainActor (KeyPress) -> KeyPress.Result)?
    /// The same for a key of the library's own fields; true when the list used it.
    var fieldInput: (@MainActor (NListInput) -> Bool)?
    var takeFocus: (@MainActor () -> Void)?
    var onNearEnd: (() -> Void)?
    /// The view over the rows, once there is one.
    weak var host: NListHostView?

    private var heights: [String: CGFloat] = [:]
    private var measuredKeys: [String] = []
    private var measuredEstimate: CGFloat = 0
    private var atBottom = true
    private var nearEndCount = -1
    private var nearEndDue = false
    private var keptHeight: CGFloat = 0
    private var pending: (key: () -> Int?, place: NRevealPlace)?

    /// The rows' places with these heights measured for the rows from `first` on; rows never drawn count as
    /// `estimate`. Worked out again only when a height or the rows changed.
    func measured(_ keys: [String], first: Int = 0, heights drawn: [CGFloat] = [], estimate: CGFloat) -> NRowSpans {
        var changed = keys != measuredKeys || estimate != measuredEstimate
        for (offset, height) in drawn.enumerated() where keys.indices.contains(first + offset) {
            let key = keys[first + offset]
            if heights[key] != height {
                heights[key] = height
                changed = true
            }
        }
        if changed || spans.count != keys.count {
            measuredKeys = keys
            measuredEstimate = estimate
            spans = NRowSpans(heights: keys.lazy.map { self.heights[$0] ?? estimate })
        }
        return spans
    }

    /// How many clicks the mouse event under way ends: 2 for a double click.
    @MainActor
    static var clicks: Int {
        guard let event = NSApp.currentEvent, event.type == .leftMouseUp || event.type == .leftMouseDown else {
            return 1
        }
        return event.clickCount
    }
}

extension NListCore {
    /// Scrolls a row into view once the change under way is laid out. `key` finds the row then: the app may have
    /// changed the rows in the same turn.
    @MainActor
    func reveal(_ place: NRevealPlace = .nearest, after seconds: Double = 0, key: @escaping () -> Int?) {
        pending = (key, place)
        DispatchQueue.main.asyncAfter(deadline: .now() + seconds) { [weak self] in
            MainActor.assumeIsolated { self?.showPending() }
        }
    }

    /// The waiting row scrolled into view, as soon as there is a view to scroll with.
    @MainActor
    func showPending() {
        guard let host, host.window != nil, let (key, place) = pending else {
            return
        }
        pending = nil
        if let index = key() {
            host.show(
                top: spans.top(index), bottom: spans.top(index + 1), place: place, onlyHidden: centersHidden)
        }
    }

    /// The list scrolled: `seen` is the part of the rows in view.
    @MainActor
    func scrolled(to seen: CGRect, total: CGFloat) {
        atBottom = NRowSpans.isAtBottom(top: seen.minY, height: seen.height, total: total)
        let near = NRowSpans.isNearEnd(top: seen.minY, height: seen.height, total: total)
        if onNearEnd != nil, nearEndCount != spans.count, near {
            // Once per number of rows.
            nearEndCount = spans.count
            nearEndDue = true
        }
    }

    /// After a scroll or a change in the rows' height: stays at the bottom, keeps a row that opened in view, and asks
    /// for the next page.
    @MainActor
    func settle() {
        if follow, atBottom {
            host?.show(top: spans.total, bottom: spans.total, place: .nearest)
        }
        if let current, let key = measuredKeys.indices.contains(current) ? measuredKeys[current] : nil {
            let height = heights[key] ?? 0
            if height > 0, height != keptHeight {
                host?.show(top: spans.top(current), bottom: spans.top(current + 1), place: .nearest)
            }
            keptHeight = height
        }
        if nearEndDue {
            nearEndDue = false
            onNearEnd?()
        }
    }
}

private struct NListKey: EnvironmentKey {
    static let defaultValue: NListCore? = nil
}

extension EnvironmentValues {
    /// The listbox or tree a row sits in, if any (ui/web's `markInsideList`).
    var nibtreeList: NListCore? {
        get { self[NListKey.self] }
        set { self[NListKey.self] = newValue }
    }

    /// Whether a selected row shows the strong color: its list, or the `NListRegion` around it, has the keyboard, or
    /// (`driven`) a field drives its list. A file row looks for a region that is a listbox, a sidebar row for a tree.
    func nibtreeListFocused(in role: NListRegionRole) -> Bool {
        nibtreeRegionFocused == role || (nibtreeList != nil && isFocused)
    }

    var nibtreeListActive: Bool {
        nibtreeRegionFocused != nil || (nibtreeList.map { isFocused || $0.driven } ?? false)
    }
}

/// A row's clicks. In a list they go to the list too, which selects the row, and a double click is the second of two
/// clicks, so selecting never waits. In an `NListRegion` they give it the keyboard, and a double click is told the same
/// way. Alone, a row has its own two gestures, or one without a `double`, whose click then never waits.
/// `single` gets the spot in the row (its `x` is the list's too, as rows start at the list's edge) and returns whether
/// the click was the row's, not a control's.
struct NRowTaps: ViewModifier {
    let single: @MainActor (CGPoint) -> Bool
    let double: (@MainActor () -> Void)?
    @Environment(\.nibtreeList) private var list
    @Environment(\.nibtreeRegion) private var region

    func body(content: Content) -> some View {
        // One choice, not one in the other: every row pays for each.
        if list != nil || region != nil {
            let space: CoordinateSpace = list == nil ? .local : .named(NListCore.space)
            content.onTapGesture(coordinateSpace: space) { spot in
                guard single(spot) else {
                    return
                }
                if NListCore.clicks == 2 {
                    double?()
                }
                if let list {
                    list.press?(spot)
                } else {
                    region?.takeFocus?()
                }
            }
        } else if let double {
            content
                .onTapGesture(count: 2, perform: double)
                .onTapGesture(coordinateSpace: .local) { spot in _ = single(spot) }
        } else {
            content.onTapGesture(coordinateSpace: .local) { spot in _ = single(spot) }
        }
    }
}
