import NibtreeTokens
import SwiftUI

/// Lines between a split grid's groups, or rounded panels apart (ui/web `look`).
public enum NSplitGridStyle: String, CaseIterable, Sendable {
    case flat, rounded
}

/// A group of an `NSplitGrid`: its id and its part of the area.
public protocol NGridGroup {
    var id: String { get }
    var rect: NGridRect { get }
}

/// The editor area split into groups (Window > Split Right / Split Down): the Swift side of ui/web `SplitGrid`
/// (docs/components/SplitGrid.md). Each group is placed by its fractions of the area, with a line between groups that
/// touch, or a gap with rounded panels. The app's split tree gives the rects; `group` draws a group and gets its
/// index, and `splitter` draws a split's `NResizeHandle` (`inPanel`), centered on its line. `onFocus` hears a press in
/// a group and the keyboard entering it. The grid takes all the room it is given and grows in its stack.
public struct NSplitGrid<Entry: NGridGroup, Content: View, Splitter: View>: View {
    private let groups: [Entry]
    private let look: NSplitGridStyle
    private let focused: String?
    private let onFocus: ((String) -> Void)?
    private let group: (Entry, Int) -> Content
    private let splitter: (NGridSplitter) -> Splitter
    private let plan: NSplitGridPlan

    /// The area at the last layout; a reference, so measuring never redraws.
    @State private var measure = NSplitMeasure()
    @State private var watch = NSplitGridWatch()
    /// The group the keyboard is in.
    @FocusState private var keyboard: String?

    public init(
        groups: [Entry], splitters: [NGridSplitter] = [], look: NSplitGridStyle = .flat, focused: String? = nil,
        onFocus: ((String) -> Void)? = nil, @ViewBuilder group: @escaping (Entry, Int) -> Content,
        @ViewBuilder splitter: @escaping (NGridSplitter) -> Splitter
    ) {
        self.groups = groups
        self.look = look
        self.focused = focused
        self.onFocus = onFocus
        self.group = group
        self.splitter = splitter
        plan = NSplitGridPlan(groups: groups.map(\.rect), splitters: splitters, gapHalf: look.gapHalf)
    }

    public var body: some View {
        if watch.isListening {
            watch.listen { pressed() }
        }
        return NSplitGridLayout(plan: plan, measure: measure) {
            // The panels are behind the groups' content, the lines over it.
            if look == .rounded {
                face
            }
            ForEach(Array(groups.enumerated()), id: \.element.id) { entry in
                section(entry.element, index: entry.offset)
            }
            if look == .flat && groups.count > 1 {
                face
            }
            ForEach(Array(plan.splitters.enumerated()), id: \.element.id) { entry in
                splitter(entry.element).layoutValue(key: NSplitGridRoleKey.self, value: .splitter(entry.offset))
            }
        }
        .contentShape(Rectangle())
        .onContinuousHover { phase in hovered(phase) }
        .onChange(of: keyboard) { _, groupId in
            if let groupId {
                onFocus?(groupId)
            }
        }
        .onDisappear { watch.stop() }
        .layoutValue(key: NStackGrows.self, value: true)
    }

    /// A group's content in a column, like the web's flex section.
    private func section(_ entry: Entry, index: Int) -> some View {
        let column = NStackLayout(
            axis: .vertical, spacing: 0, align: .stretch, justify: .start, insets: look.insets(of: entry.rect),
            fills: true)
        return column { group(entry, index) }
            .frame(minWidth: 0, maxWidth: .infinity, minHeight: 0, maxHeight: .infinity, alignment: .topLeading)
            .clipShape(NSplitGridClip(style: look))
            .focused($keyboard, equals: entry.id)
            .accessibilityElement(children: .contain)
            .accessibilityLabel(groups.count > 1 ? "Editor group \(index + 1)" : "Editor")
            .accessibilityAddTraits(focused == entry.id ? .isSelected : [])
            .layoutValue(key: NSplitGridRoleKey.self, value: .group(index))
    }

    private var face: some View {
        let (look, plan) = (look, plan)
        return Canvas(opaque: false, rendersAsynchronously: false) { context, size in
            MainActor.assumeIsolated {
                let palette = context.environment.nibtreePalette
                let scale = max(1, context.environment.displayScale)
                context.withCGContext { cg in
                    look.draw(plan, size: size, palette: palette, scale: scale, in: cg)
                }
            }
        }
        .allowsHitTesting(false)
        .layoutValue(key: NSplitGridRoleKey.self, value: .face)
    }

    private func hovered(_ phase: HoverPhase) {
        switch phase {
        case .active(let spot):
            guard onFocus != nil else {
                return
            }
            watch.spot = spot
            watch.listen { pressed() }
        case .ended:
            watch.stop()
        }
    }

    private func pressed() {
        let size = CGSize(width: measure.width, height: measure.height)
        let index = plan.group(at: watch.spot, in: size, handles: Splitter.self != EmptyView.self)
        if let index {
            onFocus?(groups[index].id)
        }
    }
}

extension NSplitGrid where Splitter == EmptyView {
    /// Without handles on the splits.
    public init(
        groups: [Entry], splitters: [NGridSplitter] = [], look: NSplitGridStyle = .flat, focused: String? = nil,
        onFocus: ((String) -> Void)? = nil, @ViewBuilder group: @escaping (Entry, Int) -> Content
    ) {
        self.init(
            groups: groups, splitters: splitters, look: look, focused: focused, onFocus: onFocus, group: group,
            splitter: { _ in EmptyView() })
    }
}
