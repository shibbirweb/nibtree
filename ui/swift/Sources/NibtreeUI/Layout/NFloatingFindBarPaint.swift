import NibtreeTokens
import SwiftUI

/// The floating find bar drawn in one canvas: its box and shadow, the field at rest, the counter and the buttons. The
/// canvas is larger than the bar by the shadow's reach, where clicks go to the view below.
struct NFloatingFindBarFace: View {
    let look: NFloatingFindBarLook
    /// Whether the field shows its focus.
    let editing: Bool
    /// Whether its text field shows the query.
    let typed: Bool
    let hovered: NFloatingFindBarButton?
    let point: (NFloatingFindBarButton?) -> Void
    let press: (NFloatingFindBarButton) -> Void

    var body: some View {
        let (look, editing, typed, hovered) = (look, editing, typed, hovered)
        Canvas(opaque: false, rendersAsynchronously: false) { context, _ in
            MainActor.assumeIsolated {
                guard let geometry = look.placed.geometry else {
                    return
                }
                let palette = context.environment.nibtreePalette
                let scale = max(1, context.environment.displayScale)
                context.withCGContext { cg in
                    cg.translateBy(x: NPopupBox.reach, y: NPopupBox.reach)
                    NFloatingFindBarPen(look: look, geometry: geometry, palette: palette, scale: scale, cg: cg)
                        .draw(editing: editing, typed: typed, hovered: hovered)
                }
            }
        }
        .contentShape(Rectangle().inset(by: NPopupBox.reach))
        .onContinuousHover { phase in
            if case .active(let spot) = phase {
                point(button(at: spot))
            } else {
                point(nil)
            }
        }
        .onTapGesture(coordinateSpace: .local) { spot in
            if let button = button(at: spot) {
                press(button)
            }
        }
        .accessibilityRepresentation {
            HStack {
                Text(look.counter)
                ForEach(NFloatingFindBarButton.allCases, id: \.self) { button in
                    Button(look.name(button)) { press(button) }.disabled(!look.isEnabled(button))
                }
            }
        }
    }

    private func button(at spot: CGPoint) -> NFloatingFindBarButton? {
        look.placed.geometry?.button(at: CGPoint(x: spot.x - NPopupBox.reach, y: spot.y - NPopupBox.reach))
    }
}

/// Draws a floating find bar in a context whose origin is the bar's top left.
@MainActor
private struct NFloatingFindBarPen {
    /// FloatingFindBar.svelte's `color-mix(in srgb, var(--danger) 13%, var(--editor-bg))` in a field with a problem.
    static let problemShare = 0.13
    /// Its `color-mix(in srgb, var(--danger) 55%, var(--border-strong))` border.
    static let problemBorderShare = 0.55
    /// Its `.icon:disabled { opacity: 0.4 }`.
    static let disabledOpacity: CGFloat = 0.4

    let look: NFloatingFindBarLook
    let geometry: NFloatingFindBarGeometry
    let palette: Palette
    let scale: CGFloat
    let cg: CGContext

    /// What SwiftUI's rounding to device pixels took from the bar's spot: WebKit draws text at the exact one.
    private var phase: CGPoint {
        let origin = look.placed.origin
        return CGPoint(x: origin.x - pixel(origin.x), y: origin.y - pixel(origin.y))
    }

    private func pixel(_ value: CGFloat) -> CGFloat { (value * scale).rounded() / scale }

    /// WebKit puts boxes and icons on whole device pixels: the edge's spot on the page, rounded, less the canvas's.
    private func across(_ x: CGFloat) -> CGFloat { pixel(x + phase.x) }
    private func down(_ y: CGFloat) -> CGFloat { pixel(y + phase.y) }

    private func snapped(_ box: CGRect) -> CGRect {
        let (left, top) = (across(box.minX), down(box.minY))
        return CGRect(x: left, y: top, width: across(box.maxX) - left, height: down(box.maxY) - top)
    }

    func draw(editing: Bool, typed: Bool, hovered: NFloatingFindBarButton?) {
        let box = snapped(CGRect(origin: .zero, size: geometry.size))
        NPopupBox.draw(box, radius: GMFloatingFindBarTokens.radius, palette: palette, in: cg)
        field(editing: editing, typed: typed)
        if !look.counter.isEmpty {
            let color = palette.cgColor(look.problem ? .danger : .textDim)
            words(look.counter, x: geometry.counterLeft, in: geometry.field, color: color)
        }
        for (button, box) in zip(NFloatingFindBarButton.allCases, geometry.buttons) {
            self.button(button, box: box, hovered: hovered == button)
        }
    }

    private func field(editing: Bool, typed: Bool) {
        let box = snapped(geometry.field)
        let (radius, border) = (GMRadius.small, NFloatingFindBarLook.border)
        var fill = palette.cgColor(.editorBg)
        var edge = palette.cgColor(editing ? .accent : .borderStrong)
        // `.field.problem` comes after `.field:focus-within`, so its border stays while editing.
        if look.problem {
            let danger = palette.cgColor(.danger)
            fill = NAvatarFace.mix(danger, fill, share: Self.problemShare)
            edge = NAvatarFace.mix(danger, palette.cgColor(.borderStrong), share: Self.problemBorderShare)
        }
        let outer = CGPath(roundedRect: box, cornerWidth: radius, cornerHeight: radius, transform: nil)
        cg.addPath(outer)
        cg.setFillColor(fill)
        cg.fillPath()
        cg.addPath(outer)
        cg.addPath(
            CGPath(
                roundedRect: box.insetBy(dx: border, dy: border), cornerWidth: radius - border,
                cornerHeight: radius - border, transform: nil))
        cg.setFillColor(edge)
        cg.fillPath(using: .evenOdd)
        let left = geometry.field.minX + border + GMFloatingFindBarTokens.fieldPaddingLeft
        icon(.search, size: .medium, x: left, in: geometry.field, color: palette.cgColor(.textFaint))
        let empty = look.query.isEmpty
        guard !typed || empty else {
            return
        }
        cg.saveGState()
        // The input clips what does not fit, as a text field scrolls its text.
        cg.clip(to: geometry.text)
        words(
            empty ? NFloatingFindBarLook.placeholder : look.query, x: geometry.text.minX, in: geometry.text,
            color: palette.cgColor(empty ? .textFaint : .text))
        cg.restoreGState()
    }

    private func button(_ button: NFloatingFindBarButton, box: CGRect, hovered: Bool) {
        let enabled = look.isEnabled(button)
        let hot = hovered && enabled
        cg.saveGState()
        if !enabled {
            cg.setAlpha(Self.disabledOpacity)
        }
        if hot {
            let radius = GMRadius.small
            cg.addPath(CGPath(roundedRect: snapped(box), cornerWidth: radius, cornerHeight: radius, transform: nil))
            cg.setFillColor(palette.cgColor(.hover))
            cg.fillPath()
        }
        icon(
            look.icon(button), size: .normal, x: box.midX - NIconSize.normal.points / 2, in: box,
            color: palette.cgColor(hot ? .text : .textDim))
        cg.restoreGState()
    }

    /// `text` on one line from `x`, centered in `box`'s height.
    private func words(_ text: String, x: CGFloat, in box: CGRect, color: CGColor) {
        cg.saveGState()
        cg.translateBy(x: x + phase.x, y: box.midY - look.line.height / 2 + phase.y)
        NTextEngine.draw(look.layout(text), line: look.line, color: color, strike: nil, scale: scale, in: cg)
        cg.restoreGState()
    }

    /// An icon from `x`, centered in `box`'s height.
    private func icon(_ name: GMIconName, size: NIconSize, x: CGFloat, in box: CGRect, color: CGColor) {
        let points = size.points
        let key = NIconImages.Key(
            name: name, points: points, lineWidth: NIconStroke.normal.width, scale: scale, color: color)
        guard let image = NIconImages.image(key, color: color) else {
            return
        }
        cg.saveGState()
        // A bitmap's y runs up, the canvas's down.
        cg.translateBy(x: across(x), y: down(box.midY - points / 2) + points)
        cg.scaleBy(x: 1, y: -1)
        cg.draw(image, in: CGRect(x: 0, y: 0, width: points, height: points))
        cg.restoreGState()
    }
}
