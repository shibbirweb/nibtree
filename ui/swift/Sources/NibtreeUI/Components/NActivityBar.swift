import AppKit
import NibtreeTokens
import SwiftUI

/// Which side of its panel an activity bar is on: its line is on the other side.
public enum NActivityBarSide: String, CaseIterable, Sendable {
    case left, right
}

/// One entry of an `NActivityBar`: a panel's button, the room that sends the rest to the bottom (the web's `null`), or
/// a short line.
public enum NActivityEntry: Sendable {
    case item(NActivityItem)
    case spacer
    case divider
}

/// A panel's button: its icon and name, an optional count badge or accent dot. `smallIcon` draws a glyph that looks
/// big at the bar's size (play) a step smaller; `active` shows it on whatever the bar's `active` says (a toggle that
/// is on by itself); `title` is the tooltip (the name by default).
public struct NActivityItem: Sendable {
    public let id: String
    public let icon: GMIconName
    public let label: String
    public let badge: Int?
    public let dot: Bool
    public let smallIcon: Bool
    public let active: Bool?
    public let title: String?
    public let badgeTone: NBadge.Tone

    public init(
        id: String, icon: GMIconName, label: String, badge: Int? = nil, dot: Bool = false, smallIcon: Bool = false,
        active: Bool? = nil, title: String? = nil, badgeTone: NBadge.Tone = .accent
    ) {
        self.id = id
        self.icon = icon
        self.label = label
        self.badge = badge
        self.dot = dot
        self.smallIcon = smallIcon
        self.active = active
        self.title = title
        self.badgeTone = badgeTone
    }
}

/// The vertical icon bar beside a side panel: the Swift side of ui/web `ActivityBar` (docs/components/ActivityBar.md).
/// One button per panel, the open one tinted with an accent line, and an optional count badge; entries after a
/// `.spacer` sit at the bottom, a `.divider` draws a short line. It is as tall as the room on offer. One canvas draws
/// every button; a button's tooltip is AppKit's while the pointer is over it.
///
/// With `movable` an icon can be dragged to another place, also in the other bar of its `NAppShell`: a line shows where
/// it lands, Escape cancels, and `onMove` gets the place. `onContextMenu` gets a right click's icon and its spot in the
/// window, where its `NMenu` opens.
public struct NActivityBar: View {
    private let entries: [NActivityEntry]
    @Binding private var active: String?
    private let label: String
    private let side: NActivityBarSide
    private let movable: Bool
    private let onSelect: ((String) -> Void)?
    private let onMove: ((String, NActivityTarget) -> Void)?
    private let onContextMenu: ((String, CGPoint) -> Void)?
    /// What it keeps, in one state: SwiftUI pays for each one.
    private struct Kept {
        let box: NActivityBarBox
        let watch: NActivityBarWatch
        /// For a bar without a shell.
        let ownDrag: NActivityDrag
        var hovered: Int?
        /// A drag began in this bar.
        var isSource = false
    }

    @State private var kept = Kept(box: NActivityBarBox(), watch: NActivityBarWatch(), ownDrag: NActivityDrag())
    @Environment(\.nibtreeActivityDrag) private var sharedDrag

    public init(
        entries: [NActivityEntry], active: Binding<String?>, label: String, side: NActivityBarSide = .left,
        movable: Bool = false, onSelect: ((String) -> Void)? = nil,
        onMove: ((String, NActivityTarget) -> Void)? = nil, onContextMenu: ((String, CGPoint) -> Void)? = nil
    ) {
        self.entries = entries
        _active = active
        self.label = label
        self.side = side
        self.movable = movable
        self.onSelect = onSelect
        self.onMove = onMove
        self.onContextMenu = onContextMenu
    }

    private var drag: NActivityDrag { sharedDrag ?? kept.ownDrag }
    private var target: NActivityTarget? { movable ? drag.target(in: side) : nil }

    private var items: [(index: Int, item: NActivityItem)] {
        entries.enumerated().compactMap { index, entry in
            if case .item(let item) = entry { (index, item) } else { nil }
        }
    }

    private func item(at index: Int?) -> NActivityItem? {
        guard let index, entries.indices.contains(index), case .item(let item) = entries[index] else {
            return nil
        }
        return item
    }

    /// The icon at a height of the bar as it is drawn now.
    private func index(at y: CGFloat) -> Int? {
        NActivityBarPlan(entries, target: target, height: kept.box.frame.height).index(at: y)
    }

    public var body: some View {
        // What a drag from the other bar finds here.
        kept.box.entries = entries
        if kept.watch.isRunning {
            // The icons and callbacks of this update, not of the one the pointer came with.
            kept.watch.start { event in uses(event) }
        }
        return bar
            .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { [box = kept.box] in box.frame = $0 }
            .onContinuousHover { phase in hovered(phase) }
            .onTapGesture(coordinateSpace: .local) { spot in
                if let item = item(at: index(at: spot.y)) {
                    select(item)
                }
            }
            .gesture(dragging, including: movable ? .all : .subviews)
            .onAppear { drag.add(kept.box, side: side) }
            .onDisappear { leave() }
            .accessibilityRepresentation { spoken }
    }

    private var bar: some View {
        let (entries, side, hot, chosen, target) = (entries, side, kept.hovered, active, target)
        let lifted = movable ? drag.id : nil
        return NActivityBarFrame(entries: entries) {
            Canvas(opaque: false, rendersAsynchronously: false) { context, size in
                MainActor.assumeIsolated {
                    let palette = context.environment.nibtreePalette
                    let scale = max(1, context.environment.displayScale)
                    let bare = context.environment.nibtreeInShellFrame
                    let paint = NActivityBarPaint(
                        entries: entries, plan: NActivityBarPlan(entries, target: target, height: size.height),
                        active: chosen, hovered: hot, lifted: lifted, side: side, bare: bare)
                    context.withCGContext { cg in
                        paint.draw(size: size, palette: palette, scale: scale, in: cg)
                    }
                }
            }
        }
    }

    private var spoken: some View {
        VStack {
            ForEach(items, id: \.index) { entry in
                Button(entry.item.label) { select(entry.item) }
                    .accessibilityAddTraits((entry.item.active ?? (entry.item.id == active)) ? .isSelected : [])
                    .modifier(NActivityBarMenuAction(open: onContextMenu.map { open in
                        { open(entry.item.id, menuSpot(of: entry.index)) }
                    }))
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(label)
    }

    /// Under an icon, for a menu that no pointer opened.
    private func menuSpot(of index: Int) -> CGPoint {
        let frame = kept.box.frame
        let plan = NActivityBarPlan(entries, height: frame.height)
        return CGPoint(x: frame.midX, y: frame.minY + plan.tops[index] + plan.heights[index])
    }

    private func select(_ item: NActivityItem) {
        active = item.id
        onSelect?(item.id)
    }
}

extension NActivityBar {
    // MARK: Events

    private func hovered(_ phase: HoverPhase) {
        guard case .active(let spot) = phase else {
            show(hovered: nil)
            if !kept.isSource {
                kept.watch.stop()
            }
            return
        }
        // An icon that is dragged lights nothing up.
        show(hovered: drag.id == nil ? index(at: spot.y) : nil)
        if onContextMenu != nil || kept.isSource {
            kept.watch.start { event in uses(event) }
        }
    }

    private func show(hovered index: Int?) {
        guard index != kept.hovered else {
            return
        }
        if let old = item(at: kept.hovered) {
            NHoverHelpHost.hide(old.title ?? old.label)
        }
        kept.hovered = index
        if let new = item(at: index) {
            NHoverHelpHost.show(new.title ?? new.label)
        }
    }

    /// Whether the bar used an event, which the app then does not get.
    private func uses(_ event: NSEvent) -> Bool {
        if NActivityBarWatch.isEscape(event) {
            return drag.cancel()
        }
        guard NActivityBarWatch.opensMenu(event), drag.id == nil, let onContextMenu, let window = event.window,
            let spot = NPopoverWatch.spot(event.locationInWindow, in: window), kept.box.frame.contains(spot),
            let item = item(at: index(at: spot.y - kept.box.frame.minY))
        else {
            return false
        }
        onContextMenu(item.id, spot)
        return true
    }

    private var dragging: some Gesture {
        DragGesture(minimumDistance: NActivityDrag.threshold, coordinateSpace: .global)
            .onChanged { value in
                if !kept.isSource {
                    begin(at: value.startLocation)
                }
                if let itemId = kept.box.dragged {
                    drag.move(itemId, to: value.location)
                }
            }
            .onEnded { _ in end() }
    }

    /// A drag that begins between two icons moves none.
    private func begin(at start: CGPoint) {
        kept.isSource = true
        kept.box.dragged = item(at: index(at: start.y - kept.box.frame.minY))?.id
        show(hovered: nil)
        kept.watch.start { event in uses(event) }
    }

    private func end() {
        kept.isSource = false
        kept.box.dragged = nil
        // The pointer's next move over the bar starts it again.
        kept.watch.stop()
        if let (itemId, target) = drag.drop() {
            onMove?(itemId, target)
        }
    }

    private func leave() {
        show(hovered: nil)
        kept.watch.stop()
        drag.remove(kept.box, side: side)
        if kept.isSource {
            kept.isSource = false
            kept.box.dragged = nil
            drag.abandon()
        }
    }
}

/// The menu of a right click for VoiceOver, on icons that have one.
private struct NActivityBarMenuAction: ViewModifier {
    let open: (() -> Void)?

    func body(content: Content) -> some View {
        if let open {
            content.accessibilityAction(named: "Show menu") { open() }
        } else {
            content
        }
    }
}

/// The bar's size: the token width and the height on offer, or its entries' when that is more or there is none.
private struct NActivityBarFrame: Layout {
    let entries: [NActivityEntry]

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let natural = NActivityBarPlan.natural(entries)
        let height = proposal.height.flatMap { $0.isFinite ? max($0, natural) : nil } ?? natural
        return CGSize(width: GMActivityBarTokens.width, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        subviews.first?.place(at: bounds.origin, anchor: .topLeading, proposal: ProposedViewSize(bounds.size))
    }
}
