import SwiftUI

/// What a list region is: a list of rows, or a tree whose rows fold (the AI panel's projects).
public enum NListRegionRole: String, CaseIterable, Sendable {
    case listbox, tree
}

/// A focusable listbox the app fills with its own grouped content (repository headers, folding groups, a commit box
/// between them) and drives with its own keys: the Swift side of ui/web `ListRegion` (docs/components/ListRegion.md).
/// It keeps the keyboard, so selected rows inside show the strong color: `NRow` in either role, `NFileRow` in a
/// listbox and `NSidebarRow` in a tree, as on the web. A click on a row or between rows gives it the keyboard. Use
/// `NList` when the rows are one flat set of items.
///
/// Its children stack with no gap, each as wide as the region, which takes the room its parent has left. They are one
/// layout, in a scroll view only once they do not fit (a scroll view is an AppKit view and costs many times the rows).
/// `lazy()`, which the web does not have, is for lists that may be long: they always scroll, and a child is made when
/// it comes into view. Give it flat children (a heading, then its rows beside it): what is inside a child is not lazy.
/// `roomAbove` is the gap that the web's stacks leave between its sections.
/// It is no prop of `init`, whose props the parity check must see in a picture: `ImageRenderer` cannot draw a scroll
/// view. `ListRegionTests` checks it.
///
/// Where the web passes DOM objects: give each selectable row `.id(...)` and pass the current one's as `activeId`;
/// `focus()` and `reveal()` are on `NListRegionControl` (`control(_:)`); `onKeyDown` returns `.handled` for a key it
/// used. VoiceOver reads the current row from the rows' own selected trait, as SwiftUI has no active descendant.
public struct NListRegion<Content: View>: View {
    private let label: String
    private let role: NListRegionRole
    private let busy: Bool
    private let activeId: String?
    private let paddingY: NSpacing
    private let onKeyDown: ((KeyPress) -> KeyPress.Result)?
    private let content: Content
    private var controller: NListRegionControl?
    private var isLazy = false
    @State private var core = NListRegionCore()
    /// The rows did not fit once: they are in a scroll view from then on, so folding a group never rebuilds them.
    @State private var scrolls = false
    @FocusState private var focused: Bool

    public init(
        label: String, role: NListRegionRole = .listbox, busy: Bool = false, activeId: String? = nil,
        paddingY: NSpacing = .none, onKeyDown: ((KeyPress) -> KeyPress.Result)? = nil,
        @ViewBuilder content: () -> Content
    ) {
        self.label = label
        self.role = role
        self.busy = busy
        self.activeId = activeId
        self.paddingY = paddingY
        self.onKeyDown = onKeyDown
        self.content = content()
    }

    /// The region with its `focus()` and `reveal()` in `control`.
    public func control(_ control: NListRegionControl) -> Self {
        var region = self
        region.controller = control
        return region
    }

    /// The region with a child made only when it comes into view.
    public func lazy() -> Self {
        var region = self
        region.isLazy = true
        return region
    }

    public var body: some View {
        let core = wired()
        return region(core)
            .contentShape(Rectangle())
            .onTapGesture { core.takeFocus?() }
            .environment(\.nibtreeRegion, core)
            .environment(\.nibtreeRegionFocused, focused ? role : nil)
            .focusable(interactions: .edit)
            .focusEffectDisabled()
            .focused($focused)
            .onKeyPress(phases: [.down, .repeat]) { press in onKeyDown?(press) ?? .ignored }
            .layoutValue(key: NStackGrows.self, value: true)
            .layoutValue(key: NStackShrinks.self, value: true)
            .accessibilityElement(children: .contain)
            .accessibilityLabel(label)
            .accessibilityValue(busy ? "Loading" : "")
    }

    /// The region's core with what the rows and the control call on this body's state.
    private func wired() -> NListRegionCore {
        let focus = $focused
        core.takeFocus = { focus.wrappedValue = true }
        core.activeId = activeId
        controller?.core = core
        return core
    }

    @ViewBuilder
    private func region(_ core: NListRegionCore) -> some View {
        if isLazy {
            NLazyRegionFrame {
                scrolling(core) {
                    LazyVStack(spacing: 0) { content }
                        .padding(.vertical, paddingY.points)
                }
            }
        } else if scrolls {
            scrolling(core) { rows(overflow: nil) }
        } else {
            rows(overflow: NOptionListOverflow(scrolls: $scrolls))
        }
    }

    private func scrolling(_ core: NListRegionCore, @ViewBuilder _ rows: () -> some View) -> some View {
        let rows = rows()
        return ScrollViewReader { proxy in
            ScrollView(.vertical) { rows }
                .onAppear { core.show = { rowId in proxy.scrollTo(rowId) } }
        }
    }

    private func rows(overflow: NOptionListOverflow?) -> some View {
        NListRegionRows(padding: paddingY.points, overflow: overflow) { content }
    }
}
