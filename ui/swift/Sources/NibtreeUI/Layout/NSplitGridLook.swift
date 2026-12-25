import AppKit
import NibtreeTokens
import SwiftUI

extension NSplitGridStyle {
    /// The line at a flat group's edge toward another group, inside its box like the web's border.
    static let line: CGFloat = 1

    var gapHalf: CGFloat { self == .rounded ? GMAppShellTokens.panelGap / 2 : 0 }

    /// The room a group's lines take from its content.
    func insets(of rect: NGridRect) -> EdgeInsets {
        guard self == .flat else {
            return EdgeInsets()
        }
        let edges = NGridEdges(of: rect)
        return EdgeInsets(
            top: edges.top ? Self.line : 0, leading: edges.left ? Self.line : 0, bottom: 0, trailing: 0)
    }

    /// Draws the lines between flat groups, or the rounded groups' panels.
    @MainActor
    func draw(_ plan: NSplitGridPlan, size: CGSize, palette: Palette, scale: CGFloat, in cg: CGContext) {
        // WebKit draws box edges on whole device pixels.
        func snap(_ value: CGFloat) -> CGFloat { (value * scale).rounded() / scale }
        for index in plan.groups.indices {
            let exact = plan.box(of: index, in: size)
            let (left, top) = (snap(exact.minX), snap(exact.minY))
            let box = CGRect(x: left, y: top, width: snap(exact.maxX) - left, height: snap(exact.maxY) - top)
            switch self {
            case .flat:
                let edges = NGridEdges(of: plan.groups[index])
                if edges.left {
                    cg.addRect(CGRect(x: box.minX, y: box.minY, width: Self.line, height: box.height))
                }
                if edges.top {
                    cg.addRect(CGRect(x: box.minX, y: box.minY, width: box.width, height: Self.line))
                }
            case .rounded:
                let radius = min(GMAppShellTokens.panelRadius, box.width / 2, box.height / 2)
                cg.addPath(CGPath(roundedRect: box, cornerWidth: radius, cornerHeight: radius, transform: nil))
            }
        }
        // One fill for all, so a see-through color is not laid twice where two lines cross.
        cg.setFillColor(palette.cgColor(self == .flat ? .borderStrong : .panel))
        cg.fillPath()
    }
}

/// Cuts a rounded group's content at its corners. A flat group's content may spill over its box, as on the web: it
/// gets the same modifier with room to spare, so changing the look keeps the content (an editor and its state).
struct NSplitGridClip: Shape {
    let style: NSplitGridStyle

    private static let spill: CGFloat = 10_000

    func path(in rect: CGRect) -> Path {
        switch style {
        case .flat: Path(rect.insetBy(dx: -Self.spill, dy: -Self.spill))
        case .rounded:
            RoundedRectangle(cornerRadius: GMAppShellTokens.panelRadius, style: .circular).path(in: rect)
        }
    }
}

/// What each subview of a split grid is, so a group or a splitter that draws nothing or several views is still placed
/// right.
enum NSplitGridRole: Sendable {
    case group(Int)
    /// The canvas of the lines or the panels.
    case face
    case splitter(Int)
}

struct NSplitGridRoleKey: LayoutValueKey {
    static let defaultValue: NSplitGridRole? = nil
}

/// Places the groups, the canvas over the whole area, and what the splitters draw centered on their lines. It takes
/// all the room it is given.
struct NSplitGridLayout: Layout {
    var plan: NSplitGridPlan
    var measure: NSplitMeasure

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        CGSize(width: proposal.width ?? 0, height: proposal.height ?? 0)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        measure.width = bounds.width
        measure.height = bounds.height
        for subview in subviews {
            guard let role = subview[NSplitGridRoleKey.self] else {
                continue
            }
            let (box, anchor): (CGRect, UnitPoint) =
                switch role {
                case .group(let index): (plan.box(of: index, in: bounds.size), .topLeading)
                case .face: (CGRect(origin: .zero, size: bounds.size), .topLeading)
                case .splitter(let index): splitter(plan.splitters[index], in: bounds.size)
                }
            subview.place(
                at: CGPoint(x: bounds.minX + box.minX, y: bounds.minY + box.minY), anchor: anchor,
                proposal: ProposedViewSize(box.size))
        }
    }

    /// The splitter's line, and the side of its content that is centered on the line's start.
    private func splitter(_ splitter: NGridSplitter, in size: CGSize) -> (CGRect, UnitPoint) {
        (plan.line(of: splitter, in: size), splitter.direction == .right ? .top : .leading)
    }
}

/// Hears the presses in a split grid while the pointer is over it, before what they hit: an editor is an AppKit view,
/// whose clicks SwiftUI's gestures do not see.
@MainActor
final class NSplitGridWatch {
    /// Where the pointer is in the grid.
    var spot = CGPoint.zero
    private var press: (() -> Void)?
    private var monitor: Any?

    var isListening: Bool { monitor != nil }

    /// Each of the grid's bodies calls it again while it listens, with its own props.
    func listen(_ press: @escaping () -> Void) {
        self.press = press
        guard monitor == nil else {
            return
        }
        monitor = NSEvent.addLocalMonitorForEvents(
            matching: [.leftMouseDown, .rightMouseDown, .otherMouseDown]
        ) { [weak self] event in
            // A press while a menu, popover or dialog is open is that layer's: it may lie over the grid.
            if let window = event.window, NOpenLayers.top(in: window) == nil {
                self?.press?()
            }
            return event
        }
    }

    func stop() {
        if let monitor {
            NSEvent.removeMonitor(monitor)
        }
        monitor = nil
        press = nil
    }
}

/// Tells the app when the keyboard enters a group. A focus watch costs more than all the rest of a group, so a grid
/// whose app does not listen has none.
struct NSplitGridFocus: ViewModifier {
    let groupId: String
    let onFocus: (String) -> Void
    /// The group the keyboard is in.
    let keyboard: FocusState<String?>.Binding

    func body(content: Content) -> some View {
        content
            .focused(keyboard, equals: groupId)
            .onChange(of: keyboard.wrappedValue) { _, now in
                if now == groupId {
                    onFocus(groupId)
                }
            }
    }
}

/// A grid whose app wants to know of a press in a group and of the keyboard entering it: it hears where the pointer is
/// and hands `area` the focus its groups share.
struct NSplitGridHearing<Area: View>: View {
    let plan: NSplitGridPlan
    let measure: NSplitMeasure
    let groupIds: [String]
    /// The splits have handles, whose presses are no group's.
    let handles: Bool
    let onFocus: (String) -> Void
    @ViewBuilder let area: (FocusState<String?>.Binding) -> Area

    @State private var watch = NSplitGridWatch()
    /// The group the keyboard is in.
    @FocusState private var keyboard: String?

    var body: some View {
        if watch.isListening {
            // With this update's props.
            watch.listen { pressed() }
        }
        return area($keyboard)
            .contentShape(Rectangle())
            .onContinuousHover { phase in
                switch phase {
                case .active(let spot):
                    watch.spot = spot
                    watch.listen { pressed() }
                case .ended:
                    watch.stop()
                }
            }
            .onDisappear { watch.stop() }
    }

    private func pressed() {
        let size = CGSize(width: measure.width, height: measure.height)
        if let index = plan.group(at: watch.spot, in: size, handles: handles) {
            onFocus(groupIds[index])
        }
    }
}
