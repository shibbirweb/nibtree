import NibtreeTokens
import SwiftUI

/// Draws a crumb popup, or one row of its scrolling list, in a context whose origin is the top left of what it draws.
/// Boxes and pictures go on whole device pixels and words keep their fractions, as in WebKit.
@MainActor
struct NCrumbPopupPaint {
    let look: NCrumbPopupLook
    /// Where the context's origin is in the window, before SwiftUI rounded it.
    let origin: CGPoint
    let palette: Palette
    let scale: CGFloat
    let cg: CGContext

    private func pixel(_ value: CGFloat) -> CGFloat { (value * scale).rounded() / scale }
    private func x(_ value: CGFloat) -> CGFloat { pixel(origin.x + value) - pixel(origin.x) }
    private func y(_ value: CGFloat) -> CGFloat { pixel(origin.y + value) - pixel(origin.y) }
    /// What the rounding took away; words add it back.
    private var shift: CGSize { CGSize(width: origin.x - pixel(origin.x), height: origin.y - pixel(origin.y)) }

    /// The box, the field with `query` (nil while the text field shows it) and, when `rows`, the whole list.
    func popup(size: CGSize, query: String?, selected: Int, rows: Bool) {
        let border = NCrumbPopupLook.border
        let box = CGRect(x: 0, y: 0, width: x(size.width), height: y(size.height))
        NPopupBox.draw(box, radius: GMRadius.control, palette: palette, in: cg)
        field(query, width: size.width)
        cg.setFillColor(palette.cgColor(.borderStrong))
        let under = y(NCrumbPopupLook.listTop - border)
        cg.fill(CGRect(x: border, y: under, width: max(0, box.width - 2 * border), height: border))
        guard rows else {
            return
        }
        let left = NCrumbPopupLook.rowInset
        let width = max(0, size.width - 2 * left)
        var top = NCrumbPopupLook.listTop + GMCrumbPopupTokens.listPadding
        for index in look.entries.indices {
            row(index, selected: index == selected, at: CGPoint(x: left, y: top), width: width)
            top += GMCrumbPopupTokens.rowHeight
        }
        for spec in look.words {
            words(spec, at: CGPoint(x: left, y: top), width: width)
            top += GMCrumbPopupTokens.rowHeight
        }
    }

    private func field(_ query: String?, width: CGFloat) {
        let border = NCrumbPopupLook.border
        let height = GMCrumbPopupTokens.fieldHeight - border
        let points = NCrumbPopupLook.magnifier
        icon(
            .search, points: points,
            at: CGPoint(x: border + GMCrumbPopupTokens.fieldPaddingX, y: border + (height - points) / 2),
            tone: .textFaint)
        guard let query else {
            return
        }
        let shown = query.isEmpty ? look.placeholder : query
        guard !shown.isEmpty else {
            return
        }
        let layout = NTextEngine.layout(
            shown, font: look.font, kerning: 0, tabular: false, truncate: false, width: nil)
        let left = NCrumbPopupLook.textLeft
        let top = shift.height + border + (height - look.line.height) / 2
        let room = max(0, width - left - NCrumbPopupLook.textRight)
        // The field has the keyboard, so a text too long for it is scrolled to its end, the caret's room included.
        let hidden = query.isEmpty ? 0 : max(0, (layout.width + NCrumbPopupLook.caretRoom - room).rounded(.up))
        cg.saveGState()
        cg.clip(to: CGRect(x: shift.width + left, y: 0, width: room, height: NCrumbPopupLook.listTop))
        cg.translateBy(x: shift.width + left - hidden, y: top)
        NTextEngine.draw(
            layout, line: look.line, color: palette.cgColor(query.isEmpty ? .textFaint : .text), strike: nil,
            scale: scale, in: cg, phase: top)
        cg.restoreGState()
    }

    /// An entry: the selection, its icon, its name and a folder's chevron.
    func row(_ index: Int, selected: Bool, at corner: CGPoint, width: CGFloat) {
        let entry = look.entries[index]
        let height = GMCrumbPopupTokens.rowHeight
        if selected {
            let (left, top) = (x(corner.x), y(corner.y))
            let box = CGRect(x: left, y: top, width: x(corner.x + width) - left, height: y(corner.y + height) - top)
            let radius = min(GMRadius.small, box.width / 2)
            cg.addPath(CGPath(roundedRect: box, cornerWidth: radius, cornerHeight: radius, transform: nil))
            cg.setFillColor(palette.cgColor(.selected))
            cg.fillPath()
        }
        let points = NIconSize.normal.points
        let lead = CGPoint(
            x: corner.x + GMCrumbPopupTokens.rowPaddingX + (GMCrumbPopupTokens.iconWidth - points) / 2,
            y: corner.y + (height - points) / 2)
        switch entry.lead {
        case .icon(let name)?:
            icon(name, points: points, at: lead, tone: entry.iconTone)
        case .file(.some(let view))?:
            let color: CGColor? = if case .mask(_, let tone) = view { palette.cgColor(tone) } else { nil }
            picture(NFileIconImages.image(view, points: points, scale: scale, color: color), points: points, at: lead)
        case .file(.none)?:
            icon(.file, points: points, at: lead, tone: entry.iconTone)
        case nil:
            break
        }
        let slot = NCrumbPopupLook.name(width: width, folder: entry.folder)
        name(entry, x: corner.x + slot.x, y: corner.y, width: slot.width)
        if entry.folder {
            let side = NCrumbPopupLook.chevron
            let left = corner.x + slot.x + slot.width + GMCrumbPopupTokens.gap
            icon(
                .chevronRight, points: side, at: CGPoint(x: left, y: corner.y + (height - side) / 2),
                tone: .textFaint)
        }
    }

    private func name(_ entry: NCrumbEntry, x left: CGFloat, y rowTop: CGFloat, width: CGFloat) {
        guard !entry.name.isEmpty, width > 0 else {
            return
        }
        let rich = look.name(entry)
        let top = shift.height + rowTop + (GMCrumbPopupTokens.rowHeight - rich.line.height) / 2
        let colors = [entry.nameTone, .textDim, .accent].map { palette.cgColor($0) }
        cg.saveGState()
        cg.clip(
            to: CGRect(x: shift.width + left, y: rowTop, width: width, height: GMCrumbPopupTokens.rowHeight + 1))
        cg.translateBy(x: shift.width + left, y: top)
        NPaletteRich.draw(
            rich.layout(width: width).line, line: rich.line, colors: colors, scale: scale, phase: top, in: cg)
        cg.restoreGState()
    }

    /// The message or the note: words that wrap are centered on their line's height, as in a CSS flex row.
    func words(_ spec: NTextSpec, at corner: CGPoint, width: CGFloat) {
        let layout = spec.layout(width: max(0, width - 2 * GMCrumbPopupTokens.rowPaddingX))
        let height = CGFloat(layout.lines.count) * spec.line.height
        let top = shift.height + corner.y + (GMCrumbPopupTokens.rowHeight - height) / 2
        cg.saveGState()
        cg.translateBy(x: shift.width + corner.x + GMCrumbPopupTokens.rowPaddingX, y: top)
        NTextEngine.draw(
            layout, line: spec.line, color: palette.cgColor(spec.tone), strike: nil, scale: scale, in: cg, phase: top)
        cg.restoreGState()
    }

    private func icon(_ name: GMIconName, points: CGFloat, at corner: CGPoint, tone: GMColorToken) {
        let color = palette.cgColor(tone)
        let lineWidth = name == .more ? GMIconStroke.heavy : NIconStroke.normal.width
        let key = NIconImages.Key(name: name, points: points, lineWidth: lineWidth, scale: scale, color: color)
        picture(NIconImages.image(key, color: color), points: points, at: corner)
    }

    private func picture(_ image: CGImage?, points: CGFloat, at corner: CGPoint) {
        guard let image else {
            return
        }
        cg.saveGState()
        // A bitmap's y runs up, the canvas's down.
        cg.translateBy(x: x(corner.x), y: y(corner.y) + points)
        cg.scaleBy(x: 1, y: -1)
        cg.draw(image, in: CGRect(x: 0, y: 0, width: points, height: points))
        cg.restoreGState()
    }
}

/// One entry of a list that scrolls, in a canvas of its own.
struct NCrumbPopupRow: View {
    let look: NCrumbPopupLook
    let index: Int
    let selected: Bool

    var body: some View {
        let (look, index, selected) = (look, index, selected)
        Canvas(opaque: false, rendersAsynchronously: false) { context, size in
            MainActor.assumeIsolated {
                let palette = context.environment.nibtreePalette
                let scale = max(1, context.environment.displayScale)
                context.withCGContext { cg in
                    NCrumbPopupPaint(look: look, origin: .zero, palette: palette, scale: scale, cg: cg)
                        .row(index, selected: selected, at: .zero, width: size.width)
                }
            }
        }
        .frame(height: GMCrumbPopupTokens.rowHeight)
        .contentShape(Rectangle())
        .accessibilityElement()
        .accessibilityLabel(look.entries[index].name)
        .accessibilityAddTraits(selected ? [.isButton, .isSelected] : .isButton)
    }
}

/// The note under the entries of a list that scrolls.
struct NCrumbPopupWords: View {
    let look: NCrumbPopupLook
    let spec: NTextSpec

    var body: some View {
        let (look, spec) = (look, spec)
        Canvas(opaque: false, rendersAsynchronously: false) { context, size in
            MainActor.assumeIsolated {
                let palette = context.environment.nibtreePalette
                let scale = max(1, context.environment.displayScale)
                context.withCGContext { cg in
                    NCrumbPopupPaint(look: look, origin: .zero, palette: palette, scale: scale, cg: cg)
                        .words(spec, at: .zero, width: size.width)
                }
            }
        }
        .frame(height: GMCrumbPopupTokens.rowHeight)
        .accessibilityElement()
        .accessibilityLabel(spec.text)
    }
}
