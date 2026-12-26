import SwiftUI

public enum NPopoverPlacement: String, CaseIterable, Sendable { case above, below }
public enum NPopoverAlign: String, CaseIterable, Sendable { case start, end }
/// As wide as the content, or 256, 300 or 360 points.
public enum NPopoverWidth: String, CaseIterable, Sendable { case auto, small, medium, large }
/// Little room for menu-like lists, more for a panel of details, or a small form's column of fields.
public enum NPopoverPadding: String, CaseIterable, Sendable { case menu, panel, form }
public enum NPopoverTextSize: String, CaseIterable, Sendable { case normal, small }
public enum NPopoverLayer: String, CaseIterable, Sendable { case anchor, window }

/// A panel anchored to its trigger, such as the AI usage details: the Swift side of ui/web `Popover`
/// (docs/components/Popover.md). Escape, or a click outside it and its trigger, closes it. `trigger` gets what opens
/// and closes it and whether it is open; without an `open` binding the popover keeps that itself.
///
/// With `layer: .anchor` the panel hangs from the trigger, over the views beside it but cut off by a scroll view around
/// it. With `layer: .window` it floats over the view that has `.nibtreePopovers()`, kept inside it: put that on every
/// window's content, since without it a window popover does not show.
///
/// `autofocus` hands the keyboard to the panel, and Escape gives it back to the view that had it. `textSize` is the
/// size that SwiftUI's own texts, `NPopupRow` and `NLink` in the panel inherit, as in CSS; other components set their
/// own. A popover or menu opened in the panel lies over it: a press there leaves this one open. An `auto` panel is as
/// wide as its content, where the web's wraps its words in a room as narrow as the trigger.
public struct NPopover<Trigger: View, Content: View>: View {
    private let given: Binding<Bool>?
    private let label: String
    private let look: NPopoverLook
    private let layer: NPopoverLayer
    private let autofocus: Bool
    private let trigger: (@escaping () -> Void, Bool) -> Trigger
    private let content: () -> Content
    @State private var own = false
    @State private var watch = NPopoverWatch()

    public init(
        open: Binding<Bool>? = nil, label: String, placement: NPopoverPlacement = .below,
        align: NPopoverAlign = .start, width: NPopoverWidth = .auto, padding: NPopoverPadding = .menu,
        textSize: NPopoverTextSize = .normal, layer: NPopoverLayer = .anchor, autofocus: Bool = false,
        @ViewBuilder trigger: @escaping (_ toggle: @escaping () -> Void, _ open: Bool) -> Trigger,
        @ViewBuilder content: @escaping () -> Content
    ) {
        given = open
        self.label = label
        look = NPopoverLook(placement: placement, align: align, width: width, padding: padding, textSize: textSize)
        self.layer = layer
        self.autofocus = autofocus
        self.trigger = trigger
        self.content = content
    }

    private var isOpen: Bool { given?.wrappedValue ?? own }

    private func show(_ open: Bool) {
        if let given {
            given.wrappedValue = open
        } else {
            own = open
        }
    }

    public var body: some View {
        let open = isOpen
        NPopoverLayout(look: look) {
            trigger({ show(!isOpen) }, open)
            if open {
                if layer == .anchor {
                    panel.layoutValue(key: NPopoverPart.self, value: .panel)
                } else {
                    mark.layoutValue(key: NPopoverPart.self, value: .mark)
                }
            }
        }
        // Where the trigger is, which this layout is as big as.
        .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { [watch] in watch.trigger = $0 }
        // Over the views after it in its stack, like the web's `z-index`.
        .zIndex(open && layer == .anchor ? NPopoverLook.order : 0)
    }

    private var panel: some View {
        NPopoverPanel(
            label: label, look: look, autofocus: autofocus, watch: watch, close: { show(false) }, content: content())
    }

    /// Nothing to see: it lies over the trigger of a window popover while that is open, and hands its panel to the view
    /// that shows it.
    private var mark: some View {
        let id = ObjectIdentifier(watch)
        let look = look
        let shown = AnyView(panel)
        return Color.clear
            .allowsHitTesting(false)
            .accessibilityHidden(true)
            .anchorPreference(key: NPopoverFloats.self, value: .bounds) { anchor in
                [NPopoverFloat(id: id, anchor: anchor, look: look, panel: { _ in shown })]
            }
    }
}
