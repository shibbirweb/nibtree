import NibtreeTokens
import SwiftUI

extension View {
    /// Shows the open `layer: .window` popovers and button menus of the views inside over this view, kept inside it.
    /// Put it on a window's content, inside `.nibtreeTheme`.
    public func nibtreePopovers() -> some View {
        modifier(NPopoverHost())
    }
}

/// An open window popover, button menu or drag label on its way to the host: where its trigger is, and what to show for
/// it.
struct NPopoverFloat: Identifiable {
    let id: ObjectIdentifier
    let anchor: Anchor<CGRect>
    /// The panel's look, by which the host places it; nil for a menu or a label, which fills the room and places
    /// itself.
    let look: NPopoverLook?
    /// What to show, given where the trigger is in the room.
    let panel: @MainActor (CGRect) -> AnyView
}

struct NPopoverFloats: PreferenceKey {
    static var defaultValue: [NPopoverFloat] { [] }

    static func reduce(value: inout [NPopoverFloat], nextValue: () -> [NPopoverFloat]) {
        value += nextValue()
    }
}

private struct NFloatsKey: EnvironmentKey {
    static let defaultValue = false
}

extension EnvironmentValues {
    /// Whether a view around shows what is sent up in `NPopoverFloats`.
    var nibtreeFloats: Bool {
        get { self[NFloatsKey.self] }
        set { self[NFloatsKey.self] = newValue }
    }
}

private struct NPopoverHost: ViewModifier {
    func body(content: Content) -> some View {
        content
            .environment(\.nibtreeFloats, true)
            .overlayPreferenceValue(NPopoverFloats.self, alignment: .topLeading) { floats in
                if !floats.isEmpty {
                    // The panels are a room of their own: a popover or menu opened in one floats over it. `AnyView`, as
                    // a view cannot be made of its own type.
                    AnyView(NPopoverPanels(floats: floats).modifier(NPopoverHost()))
                }
            }
            // Shown here: a host further out must not show them again.
            .transformPreference(NPopoverFloats.self) { $0 = [] }
    }
}

private struct NPopoverPanels: View {
    let floats: [NPopoverFloat]

    var body: some View {
        GeometryReader { room in
            NPopoverRoom {
                ForEach(floats) { float in
                    let trigger = room[float.anchor]
                    float.panel(trigger).layoutValue(
                        key: NPopoverSpot.self, value: float.look.map { NPopoverSpot(trigger: trigger, look: $0) })
                }
            }
        }
    }
}

/// Where a floating panel's trigger is in the room, and the panel's look.
private struct NPopoverSpot: LayoutValueKey {
    static let defaultValue: NPopoverSpot? = nil

    let trigger: CGRect
    let look: NPopoverLook
}

/// The whole room on offer, with each panel by its trigger and each menu over all of it. A panel wider than the room
/// gets the room's width.
private struct NPopoverRoom: Layout {
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        proposal.replacingUnspecifiedDimensions(by: .zero)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let widest = max(0, bounds.width - 2 * GMPopoverTokens.windowInset)
        for subview in subviews {
            guard let spot = subview[NPopoverSpot.self] else {
                subview.place(at: bounds.origin, anchor: .topLeading, proposal: ProposedViewSize(bounds.size))
                continue
            }
            var size = subview.sizeThatFits(.unspecified)
            if size.width > widest {
                size = subview.sizeThatFits(ProposedViewSize(width: widest, height: nil))
            }
            let corner = NPopoverPlace.corner(
                of: size, trigger: spot.trigger, placement: spot.look.placement, align: spot.look.align,
                room: bounds.size)
            subview.place(
                at: CGPoint(x: bounds.minX + corner.x, y: bounds.minY + corner.y), anchor: .topLeading,
                proposal: ProposedViewSize(size))
        }
    }
}
