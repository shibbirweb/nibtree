import AppKit
import NibtreeTokens
import SwiftUI

/// Popover.svelte's sizes for its props.
struct NPopoverLook: Equatable, Sendable {
    let placement: NPopoverPlacement
    let align: NPopoverAlign
    let width: NPopoverWidth
    let padding: NPopoverPadding
    let textSize: NPopoverTextSize

    /// The web's `z-index`, which only has to be above the views beside the popover.
    static let order = 600.0

    /// The panel's width, border included, or nil for its content's.
    var points: CGFloat? {
        switch width {
        case .auto: nil
        case .small: GMPopoverWidth.small
        case .medium: GMPopoverWidth.medium
        case .large: GMPopoverWidth.large
        }
    }

    /// The border and the padding.
    var insets: EdgeInsets {
        let (x, y): (CGFloat, CGFloat) =
            switch padding {
            case .menu: (GMPopoverTokens.padding, GMPopoverTokens.padding)
            case .panel: (GMPopoverTokens.panelPaddingX, GMPopoverTokens.panelPaddingY)
            case .form: (GMPopoverTokens.formPadding, GMPopoverTokens.formPadding)
            }
        let border = NPopupBox.border
        return EdgeInsets(top: y + border, leading: x + border, bottom: y + border, trailing: x + border)
    }

    /// Between the content's views: a form's fields.
    var gap: CGFloat { padding == .form ? GMPopoverTokens.formGap : 0 }

    var font: NTypography.FontKey {
        NTypography.FontKey(GMTextStyles.body, size: textSize == .small ? GMFontSize.small : nil)
    }
}

/// The open panel: its content in a column in a popup box. While it shows, `watch` closes it on Escape and on a click
/// outside.
struct NPopoverPanel<Content: View>: View {
    let label: String
    let look: NPopoverLook
    let autofocus: Bool
    let watch: NPopoverWatch
    let close: () -> Void
    let content: Content
    @FocusState private var focused: Bool

    var body: some View {
        let watch = watch
        let column = NStackLayout(
            axis: .vertical, spacing: look.gap, align: .stretch, justify: .start, insets: look.insets,
            width: look.points)
        column { content }
            .background { NPopupBox(radius: GMPopoverTokens.radius) }
            // Clicks on the panel's own background stay on it.
            .contentShape(Rectangle())
            .onTapGesture {}
            .environment(\.nibtreeCurrentColor, .text)
            .environment(\.nibtreeInheritedSize, look.textSize == .small ? GMFontSize.small : nil)
            .font(NTypography.font(look.font))
            .modifier(NPopoverFocus(autofocus: autofocus, focused: $focused))
            .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { watch.panel = $0 }
            .modifier(NLayerWindow { opened(in: $0) })
            .onAppear { watch.isShown = true }
            .onDisappear {
                watch.isShown = false
                watch.stop()
            }
            .accessibilityElement(children: .contain)
            .accessibilityLabel(label)
    }

    private func opened(in window: NSWindow) {
        guard watch.isShown else {
            return
        }
        watch.start(in: window, remembering: autofocus) { byEscape in
            let inside = focused || watch.holdsKeyboard
            close()
            if byEscape && autofocus && inside {
                watch.keyboard.giveBackSoon()
            }
        }
        if autofocus {
            focused = true
        }
    }
}

/// The panel's hold on the keyboard, only for one that takes it: a focus watch costs more than the rest of a small
/// panel.
private struct NPopoverFocus: ViewModifier {
    let autofocus: Bool
    let focused: FocusState<Bool>.Binding

    func body(content: Content) -> some View {
        if autofocus {
            content.focused(focused)
        } else {
            content
        }
    }
}

/// What a view in `NPopoverLayout` is.
enum NPopoverPart: LayoutValueKey {
    case trigger, panel, mark

    static let defaultValue = NPopoverPart.trigger
}

/// The trigger's box, as wide as a stack offers it like the web's flex box, with the panel hanging out of it: the
/// panel takes no room, like a CSS absolute box.
struct NPopoverLayout: Layout {
    let look: NPopoverLook

    /// The trigger's views in a row at their own widths, or a single one in the width on offer when it is too wide.
    private func sizes(_ triggers: [LayoutSubview], width: CGFloat?) -> [CGSize] {
        let natural = triggers.map { $0.sizeThatFits(.unspecified) }
        guard let width, triggers.count == 1, natural[0].width > width else {
            return natural
        }
        return [triggers[0].sizeThatFits(ProposedViewSize(width: width, height: nil))]
    }

    private func triggers(_ subviews: Subviews) -> [LayoutSubview] {
        subviews.filter { $0[NPopoverPart.self] == .trigger }
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let offer = proposal.width.flatMap { $0.isFinite ? $0 : nil }
        let sizes = sizes(triggers(subviews), width: offer)
        let width: CGFloat = sizes.reduce(0) { $0 + $1.width }
        return CGSize(width: max(width, offer ?? width), height: sizes.map(\.height).max() ?? 0)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let triggers = triggers(subviews)
        var x = bounds.minX
        for (trigger, size) in zip(triggers, sizes(triggers, width: bounds.width)) {
            trigger.place(
                at: CGPoint(x: x, y: bounds.minY), anchor: .topLeading,
                proposal: ProposedViewSize(width: size.width, height: bounds.height))
            x += size.width
        }
        for subview in subviews {
            switch subview[NPopoverPart.self] {
            case .trigger: break
            case .mark:
                subview.place(at: bounds.origin, anchor: .topLeading, proposal: ProposedViewSize(bounds.size))
            case .panel:
                let size = subview.sizeThatFits(.unspecified)
                let corner = NPopoverPlace.corner(
                    of: size, trigger: bounds, placement: look.placement, align: look.align)
                subview.place(at: corner, anchor: .topLeading, proposal: ProposedViewSize(size))
            }
        }
    }
}
