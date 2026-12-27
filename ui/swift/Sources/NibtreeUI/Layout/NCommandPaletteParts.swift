import NibtreeTokens
import SwiftUI

/// The popup's box and shadow, the lines between its parts, and the field's icon, text at rest and status, in one
/// canvas, with the message of an empty list. It reaches past the popup by the shadow.
struct NCommandPaletteFace: View {
    let look: NCommandPaletteLook
    let icon: GMIconName
    /// What is typed; nil once a text field shows it. The placeholder is always drawn here: a text field gives its
    /// own another color.
    let query: String?
    let placed: NCommandPalettePlaced
    /// The list is empty, so its message stands in its place.
    let hasMessage: Bool

    var body: some View {
        let face = self
        let spoken = [look.status?.text, hasMessage ? look.message.text : nil]
            .compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: ", ")
        Canvas(opaque: false, rendersAsynchronously: false) { context, size in
            MainActor.assumeIsolated {
                let palette = context.environment.nibtreePalette
                let scale = max(1, context.environment.displayScale)
                context.withCGContext { cg in
                    face.draw(size: size, palette: palette, scale: scale, in: cg)
                }
            }
        }
        .accessibilityLabel(spoken)
        .accessibilityHidden(spoken.isEmpty)
    }

    private func draw(size: CGSize, palette: Palette, scale: CGFloat, in cg: CGContext) {
        let reach = NPopupBox.reach
        let box = CGRect(x: reach, y: reach, width: size.width - 2 * reach, height: size.height - 2 * reach)
        NPopupBox.draw(box, radius: look.radius, palette: palette, in: cg)
        cg.translateBy(x: reach, y: reach)
        // SwiftUI rounds the canvas to a device pixel. Words go at the exact place, all else on whole device pixels.
        let origin = placed.origin
        let phase = CGPoint(
            x: origin.x - (origin.x * scale).rounded() / scale, y: origin.y - (origin.y * scale).rounded() / scale)
        func snap(_ corner: CGPoint) -> CGPoint {
            CGPoint(
                x: ((corner.x + phase.x) * scale).rounded() / scale,
                y: ((corner.y + phase.y) * scale).rounded() / scale)
        }
        let (places, border) = (placed.places, NCommandPaletteLook.border)
        cg.setFillColor(palette.cgColor(.borderStrong))
        for line in places.lines {
            let top = snap(CGPoint(x: 0, y: line)).y
            cg.fill(CGRect(x: border, y: top, width: max(0, box.width - 2 * border), height: border))
        }
        drawIcon(at: snap(places.icon), color: palette.cgColor(.textDim), scale: scale, in: cg)
        drawQuery(in: CGRect(origin: snap(places.query.origin), size: places.query.size), palette, scale, cg)
        if let status = look.status {
            draw(status, in: places.status.offsetBy(dx: phase.x, dy: phase.y), palette, scale, cg)
        }
        if hasMessage, let line = places.message {
            let room = line.insetBy(dx: GMCommandPaletteTokens.rowPaddingX, dy: 0)
            draw(look.message, in: room.offsetBy(dx: phase.x, dy: phase.y), palette, scale, cg)
        }
    }

    /// Words from the left of a box, in the middle of its height.
    private func draw(_ spec: NTextSpec, in box: CGRect, _ palette: Palette, _ scale: CGFloat, _ cg: CGContext) {
        let layout = spec.layout(width: box.width)
        let height = CGFloat(layout.lines.count) * spec.line.height
        cg.saveGState()
        cg.translateBy(x: box.minX, y: box.midY - height / 2)
        NTextEngine.draw(layout, line: spec.line, color: palette.cgColor(spec.tone), strike: nil, scale: scale, in: cg)
        cg.restoreGState()
    }

    private func drawIcon(at corner: CGPoint, color: CGColor, scale: CGFloat, in cg: CGContext) {
        let points = NCommandPaletteLook.iconSize.points
        let stroke = icon == .more ? GMIconStroke.heavy : NIconStroke.normal.width
        let key = NIconImages.Key(name: icon, points: points, lineWidth: stroke, scale: scale, color: color)
        guard let image = NIconImages.image(key, color: color) else {
            return
        }
        cg.saveGState()
        cg.translateBy(x: corner.x, y: corner.y + points)
        cg.scaleBy(x: 1, y: -1)
        cg.draw(image, in: CGRect(x: 0, y: 0, width: points, height: points))
        cg.restoreGState()
    }

    /// The text at rest: what is typed, or the placeholder. The part that does not fit is cut off, as a text field
    /// scrolls its text.
    private func drawQuery(in box: CGRect, _ palette: Palette, _ scale: CGFloat, _ cg: CGContext) {
        guard let query else {
            return
        }
        let text = query.isEmpty ? look.placeholder : query
        guard !text.isEmpty else {
            return
        }
        let layout = NTextEngine.layout(
            text, font: look.font, kerning: 0, tabular: false, truncate: false, width: nil)
        let color = palette.cgColor(query.isEmpty ? .textFaint : .text)
        cg.saveGState()
        cg.clip(to: box)
        cg.translateBy(x: box.minX, y: box.minY)
        NTextEngine.draw(layout, line: look.line, color: color, strike: nil, scale: scale, in: cg)
        cg.restoreGState()
    }
}

/// A section's title at the end of its line, in a list that scrolls.
struct NCommandPaletteWords: View {
    let spec: NTextSpec

    var body: some View {
        NTextCanvas(spec: spec)
            .accessibilityLabel(spec.text)
            .frame(maxWidth: .infinity, alignment: .trailing)
            .padding(.horizontal, GMCommandPaletteTokens.rowPaddingX)
            .frame(height: GMCommandPaletteTokens.rowHeight)
    }
}
