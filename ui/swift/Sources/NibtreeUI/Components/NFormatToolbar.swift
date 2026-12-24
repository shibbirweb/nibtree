import NibtreeTokens
import SwiftUI

/// One button of an `NFormatToolbar`: its icon and its name, which is also its tooltip. `menu` shows a chevron, for a
/// tool that opens a menu.
public struct NFormatTool: Sendable {
    public let id: String
    public let icon: GMIconName
    public let label: String
    public let disabled: Bool
    public let menu: Bool

    public init(id: String, icon: GMIconName, label: String, disabled: Bool = false, menu: Bool = false) {
        self.id = id
        self.icon = icon
        self.label = label
        self.disabled = disabled
        self.menu = menu
    }
}

/// A row of formatting buttons above a text, like the Markdown toolbar: the Swift side of ui/web `FormatToolbar`
/// (docs/components/FormatToolbar.md). A nil in `items` starts a new group behind a thin line. Tools that do not fit
/// go on to a new line. `onAction` gets the pressed tool and its box in the window, whose bottom left corner is where
/// a menu tool's `NMenu` opens.
///
/// A click does not take the keyboard's focus, so the text keeps its selection. With the focus (the Tab key), Left,
/// Right, Home and End move between the tools, and Return or Space presses one. One canvas draws every tool.
public struct NFormatToolbar: View {
    private let label: String
    private let onAction: (String, CGRect) -> Void
    private let look: NFormatToolbarLook
    @State private var spot = NFormatToolbarSpot()
    @State private var hovered: Int?
    /// The tool the keyboard is on.
    @State private var current = 0

    public init(items: [NFormatTool?], label: String, onAction: @escaping (String, CGRect) -> Void) {
        self.label = label
        self.onAction = onAction
        look = NFormatToolbarLook(items: items)
    }

    public var body: some View {
        let (look, spot, hot, focus) = (look, spot, hovered, look.focus(current))
        NFormatToolbarFrame(look: look) {
            Canvas(opaque: false, rendersAsynchronously: false) { context, size in
                MainActor.assumeIsolated {
                    let palette = context.environment.nibtreePalette
                    let scale = max(1, context.environment.displayScale)
                    let focused = context.environment.isFocused ? focus : nil
                    context.withCGContext { cg in
                        look.draw(lit: [hot, focused], size: size, palette: palette, scale: scale, in: cg)
                    }
                }
            }
        }
        .onGeometryChange(for: CGPoint.self) { $0.frame(in: .global).origin } action: { spot.corner = $0 }
        .onContinuousHover { phase in
            switch phase {
            case .active(let place):
                point(at: look.index(at: place))
            case .ended:
                point(at: nil)
            }
        }
        .onTapGesture(coordinateSpace: .local) { place in press(look.index(at: place)) }
        .onDisappear { point(at: nil) }
        // Like a button's: the Tab key gives it the focus, a click does not.
        .focusable(focus != nil, interactions: .activate)
        .focusEffectDisabled()
        .onKeyPress(keys: [.leftArrow, .rightArrow, .home, .end, .return, .space]) { event in
            press(key: event.key)
        }
        .accessibilityRepresentation { spoken }
    }

    /// The tools as VoiceOver reads them: a button each.
    private var spoken: some View {
        HStack {
            ForEach(look.items.indices, id: \.self) { index in
                if let tool = look.items[index] {
                    Button(tool.label) { press(index) }
                        .disabled(tool.disabled)
                        .accessibilityHint(tool.menu ? "Opens a menu" : "")
                }
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(label)
    }

    private func press(_ index: Int?) {
        guard let index, let tool = look.tool(at: index), !tool.disabled else {
            return
        }
        let frames = look.placed.plan.frames
        let frame = frames.indices.contains(index) ? frames[index] : .zero
        onAction(tool.id, frame.offsetBy(dx: spot.corner.x, dy: spot.corner.y))
    }

    /// A key on the focused tool.
    private func press(key: KeyEquivalent) -> KeyPress.Result {
        guard let focus = look.focus(current) else {
            return .ignored
        }
        if let move = NMenuBarLook.move(for: key) {
            current = NRoving.next(focus, count: look.items.count, key: move, disabled: look.skips)
        } else {
            press(focus)
        }
        return .handled
    }

    /// The pointer came to a tool, or left them: its color and tooltip.
    private func point(at index: Int?) {
        guard index != hovered else {
            return
        }
        if let old = look.tool(at: hovered) {
            NHoverHelpHost.hide(old.label)
        }
        hovered = index
        if let new = look.tool(at: index) {
            NHoverHelpHost.show(new.label)
        }
    }
}
