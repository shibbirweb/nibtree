import NibtreeTokens
import SwiftUI

extension NTreeRowLook {
    /// The row's background, by the web's cascade: chosen (strong with the keyboard), open, hovered, drop target.
    private func background(hovering: Bool, strong: Bool, palette: Palette) -> CGColor? {
        if selected && focused && strong {
            return palette.cgColor(.selected)
        }
        if selected || open {
            return palette.cgColor(.selectedInactive)
        }
        if hovering {
            return palette.cgColor(.hover)
        }
        guard dropTarget else {
            return nil
        }
        let accent = palette.cgColor(.accent)
        return accent.copy(alpha: accent.alpha * Self.dropShare)
    }

    /// The whole row but the Tree's own icon and detail and the rename field.
    @MainActor
    func draw(
        hovering: Bool, strong: Bool, placed: NTreeRowPlaced, size: CGSize, palette: Palette, scale: CGFloat,
        in cg: CGContext
    ) {
        if let fill = background(hovering: hovering, strong: strong, palette: palette) {
            cg.setFillColor(fill)
            cg.fill(CGRect(origin: .zero, size: size))
        }
        let parts = parts(width: size.width, icon: placed.icon, detail: placed.detail)
        let brush = NTreeRowBrush(origin: placed.origin, size: size, palette: palette, scale: scale, cg: cg)
        if isFolder {
            brush.glyph(expanded ? .chevronDown : .chevronRight, .compact, x: parts.chevron, tone: .textDim)
        }
        if let icon, placed.icon == nil, let x = parts.icon {
            cg.saveGState()
            cg.setAlpha(cut ? CGFloat(Self.fadedShare) : 1)
            brush.glyph(icon, .normal, x: x, tone: iconTone)
            cg.restoreGState()
        }
        if !renaming, parts.nameWidth > 0 {
            drawName(parts: parts, brush: brush)
        }
        if let tag, let x = parts.tag, let tagWidth {
            drawTag(tag, x: x, width: tagWidth, brush: brush)
        }
        if let x = parts.mark {
            drawMark(x: x, brush: brush)
        }
    }

    /// The name, cut with an ellipsis to its room; a cut row's fades with its line-through as one.
    @MainActor
    private func drawName(parts: Parts, brush: NTreeRowBrush) {
        let cg = brush.cg
        cg.saveGState()
        // `overflow: hidden`: WebKit clips to the name's box on whole device pixels.
        cg.clip(to: brush.snapped(CGRect(x: parts.name, y: 0, width: parts.nameWidth, height: brush.size.height)))
        if cut {
            cg.setAlpha(CGFloat(Self.fadedShare))
            cg.beginTransparencyLayer(auxiliaryInfo: nil)
        }
        brush.words(name, x: parts.name, top: (brush.size.height - name.line.height) / 2, room: parts.nameWidth)
        if cut {
            cg.endTransparencyLayer()
        }
        cg.restoreGState()
    }

    /// `Tag`'s small outline: its box on whole device pixels, its word at the exact spot.
    @MainActor
    private func drawTag(_ tag: NTextSpec, x: CGFloat, width: CGFloat, brush: NTreeRowBrush) {
        let start = NTagBox(variant: .outline, size: .small).textOrigin
        let height = tag.line.height + 2 * start.y
        let top = (brush.size.height - height) / 2
        let box = brush.snapped(CGRect(x: x, y: top, width: width, height: height))
        let cg = brush.cg
        cg.saveGState()
        cg.translateBy(x: box.minX, y: box.minY)
        NTagBox.draw(size: box.size, in: cg, fill: nil, border: brush.palette.cgColor(.borderStrong))
        cg.restoreGState()
        brush.words(tag, x: x + start.x, top: top + start.y, room: nil)
    }

    /// The badge letter centered in its column, the dot, or the ignored mark.
    @MainActor
    private func drawMark(x: CGFloat, brush: NTreeRowBrush) {
        switch mark {
        case .badge(let badge):
            let width = NTextMetrics.width(of: badge.text, font: badge.font, kerning: 0)
            // A badge wider than its column starts at the column's start, as CSS centers only what fits.
            let left = x + max(0, (GMTreeTokens.badgeWidth - width) / 2)
            brush.words(badge, x: left, top: (brush.size.height - badge.line.height) / 2, room: nil)
        case .dot:
            guard let tone else {
                return
            }
            let side = GMTreeTokens.dotSize
            brush.cg.setFillColor(brush.palette.cgColor(tone))
            brush.cg.fillEllipse(
                in: brush.snapped(CGRect(x: x, y: (brush.size.height - side) / 2, width: side, height: side)))
        case .ignored:
            let left = x + (GMTreeTokens.badgeWidth - NIconSize.medium.points) / 2
            brush.glyph(.circleSlash, .medium, x: left, tone: .textFaint)
        case nil:
            break
        }
    }
}

/// Draws a row's icons and words as WebKit places them: icons and boxes on whole device pixels of the page, words at
/// fractions of a point. The canvas itself sits on whole device pixels, so its own fraction is put back.
struct NTreeRowBrush {
    let origin: CGPoint
    let size: CGSize
    let palette: Palette
    let scale: CGFloat
    let cg: CGContext

    private func pixel(_ value: CGFloat) -> CGFloat { (value * scale).rounded() / scale }

    /// A box of the row with every edge on a whole device pixel of the page.
    func snapped(_ box: CGRect) -> CGRect {
        let left = pixel(origin.x + box.minX)
        let top = pixel(origin.y + box.minY)
        return CGRect(
            x: left - pixel(origin.x), y: top - pixel(origin.y), width: pixel(origin.x + box.maxX) - left,
            height: pixel(origin.y + box.maxY) - top)
    }

    /// An icon at `x`, centered on the row.
    func glyph(_ name: GMIconName, _ iconSize: NIconSize, x: CGFloat, tone: GMColorToken) {
        let points = iconSize.points
        let color = palette.cgColor(tone)
        let stroke = name == .more ? GMIconStroke.heavy : NIconStroke.normal.width
        let key = NIconImages.Key(name: name, points: points, lineWidth: stroke, scale: scale, color: color)
        guard let image = NIconImages.image(key, color: color) else {
            return
        }
        let corner = snapped(CGRect(x: x, y: (size.height - points) / 2, width: points, height: points)).origin
        cg.saveGState()
        cg.translateBy(x: corner.x, y: corner.y + points)
        // A bitmap's y runs up, the canvas's down.
        cg.scaleBy(x: 1, y: -1)
        cg.draw(image, in: CGRect(x: 0, y: 0, width: points, height: points))
        cg.restoreGState()
    }

    /// Words with their line's top at `top`, cut to `room` when it is set.
    @MainActor
    func words(_ spec: NTextSpec, x: CGFloat, top: CGFloat, room: CGFloat?) {
        let shift = CGSize(width: origin.x - pixel(origin.x), height: origin.y - pixel(origin.y))
        let strike = spec.strike ? palette.cgColor(.textFaint) : nil
        cg.saveGState()
        cg.translateBy(x: shift.width + x, y: shift.height + top)
        NTextEngine.draw(
            spec.layout(width: room), line: spec.line, color: palette.cgColor(spec.tone), strike: strike, scale: scale,
            in: cg, phase: shift.height + top)
        cg.restoreGState()
    }
}
