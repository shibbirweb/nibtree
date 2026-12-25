import NibtreeTokens
import SwiftUI

/// The find bar drawn in one canvas: its panel, the fields at rest, the counter and the buttons.
struct NFindBarFace: View {
    let look: NFindBarLook
    /// The field that shows its focus.
    let editing: NFindField?
    /// The field whose text its text field shows.
    let typed: NFindField?
    let hovered: NFindBarPart?
    let press: (NFindBarPart) -> Void

    var body: some View {
        let (look, editing, typed, hovered) = (look, editing, typed, hovered)
        Canvas(opaque: false, rendersAsynchronously: false) { context, size in
            MainActor.assumeIsolated {
                let palette = context.environment.nibtreePalette
                let scale = max(1, context.environment.displayScale)
                context.withCGContext { cg in
                    let pen = NFindBarPen(look: look, palette: palette, scale: scale, cg: cg)
                    pen.draw(size: size, editing: editing, typed: typed, hovered: hovered)
                }
            }
        }
        .accessibilityRepresentation {
            HStack {
                Text(look.counter)
                ForEach(look.buttons, id: \.self) { part in
                    Button(look.name(part)) { press(part) }.disabled(!look.isEnabled(part))
                }
            }
        }
    }
}

/// Draws a find bar in a context whose origin is the bar's top left.
@MainActor
private struct NFindBarPen {
    /// FindBar.svelte's `color-mix(in srgb, var(--danger) 13%, var(--editor-bg))` in a field with a problem.
    static let problemShare = 0.13
    /// Its `color-mix(in srgb, var(--danger) 55%, var(--border-strong))` border.
    static let problemBorderShare = 0.55
    /// Its `button:disabled { opacity: 0.4 }`.
    static let disabledOpacity: CGFloat = 0.4

    let look: NFindBarLook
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

    func draw(size: CGSize, editing: NFindField?, typed: NFindField?, hovered: NFindBarPart?) {
        let geometry = look.placed.geometry ?? look.geometry(width: size.width)
        cg.setFillColor(palette.cgColor(.panel))
        cg.fill(CGRect(origin: .zero, size: size))
        cg.setFillColor(palette.cgColor(.borderStrong))
        let edge = NFindBarLook.bottomEdge
        cg.fill(CGRect(x: 0, y: size.height - edge, width: size.width, height: edge))
        field(.find, geometry, editing: editing == .find, typed: typed == .find)
        if look.replaceOpen {
            field(.replace, geometry, editing: editing == .replace, typed: typed == .replace)
        }
        if let left = geometry.counterLeft, !look.counter.isEmpty {
            let color = palette.cgColor(look.problem == nil ? .textDim : .danger)
            words(look.counter, x: left, in: geometry.find, color: color)
        }
        for button in geometry.buttons {
            self.button(button, hovered: hovered == button.part)
        }
    }

    private func field(_ field: NFindField, _ geometry: NFindBarGeometry, editing: Bool, typed: Bool) {
        let box = snapped(geometry.box(field))
        let radius = GMFindBarTokens.radius
        let border = NFindBarGeometry.border
        var fill = palette.cgColor(.editorBg)
        var edge = palette.cgColor(editing ? .accent : .borderStrong)
        // `.field.problem` comes after `.field:focus-within`, so its border stays while editing.
        if field == .find, look.problem != nil {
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
        if field == .find {
            let left = geometry.find.minX + border + GMSpace.s3
            icon(.search, size: .medium, x: left, in: geometry.find, color: palette.cgColor(.textFaint))
        }
        let text = look.text(field)
        guard !typed || text.isEmpty else {
            return
        }
        let spot = geometry.textBox(field)
        cg.saveGState()
        // The input clips what does not fit, as a text field scrolls its text.
        cg.clip(to: spot)
        words(
            text.isEmpty ? look.name(.field(field)) : text, x: spot.minX, in: spot,
            color: palette.cgColor(text.isEmpty ? .textFaint : .text))
        cg.restoreGState()
    }

    private func button(_ button: NFindBarGeometry.Button, hovered: Bool) {
        let (part, box) = (button.part, button.box)
        let enabled = look.isEnabled(part)
        let hot = hovered && enabled
        cg.saveGState()
        if !enabled {
            cg.setAlpha(Self.disabledOpacity)
        }
        if hot {
            let radius = GMFindBarTokens.radius
            cg.addPath(CGPath(roundedRect: snapped(box), cornerWidth: radius, cornerHeight: radius, transform: nil))
            cg.setFillColor(palette.cgColor(.hover))
            cg.fillPath()
        }
        let color = palette.cgColor(hot ? .text : .textDim)
        if let name = look.icon(part) {
            icon(name, size: .normal, x: box.midX - NIconSize.normal.points / 2, in: box, color: color)
        } else {
            let name = look.name(part)
            words(name, x: box.midX - look.width(of: name) / 2, in: box, color: color)
        }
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
