import CoreText
import NibtreeTokens
import SwiftUI

extension NPaletteRowLook {
    /// Where the canvas sits on the window's device pixels, for snapping boxes and pictures as WebKit does.
    private struct Grid {
        let origin: CGPoint
        let scale: CGFloat

        func pixel(_ value: CGFloat) -> CGFloat { (value * scale).rounded() / scale }
        /// What SwiftUI's rounding of the canvas's spot took away; text adds it back to sit at WebKit's fractions.
        var shift: CGSize { CGSize(width: origin.x - pixel(origin.x), height: origin.y - pixel(origin.y)) }
        func x(_ value: CGFloat) -> CGFloat { pixel(origin.x + value) - pixel(origin.x) }
        func y(_ value: CGFloat) -> CGFloat { pixel(origin.y + value) - pixel(origin.y) }
    }

    /// The whole row but its `end` buttons: the selection, the lead, the title and the parts after it.
    @MainActor
    func draw(size: CGSize, palette: Palette, scale: CGFloat, in cg: CGContext) {
        let grid = Grid(origin: placed.origin, scale: scale)
        let slots = placed.slots
        if selected {
            let radius = GMRadius.small
            cg.addPath(
                CGPath(
                    roundedRect: CGRect(origin: .zero, size: size), cornerWidth: radius, cornerHeight: radius,
                    transform: nil))
            cg.setFillColor(palette.cgColor(.selected))
            cg.fillPath()
        }
        if let slot = slots[.lead], let lead {
            paintLead(lead, slot: slot, size: size, grid: grid, palette: palette, in: cg)
        }
        if let slot = slots[.title], let line = placed.title {
            let colors = [titleTone, .textDim, .accent].map { palette.cgColor($0) }
            rich(line, line: title.line, x: slot.x, slot: slot, colors: colors, size: size, grid: grid, in: cg)
        }
        if let slot = slots[.check] {
            icon(.check, points: NIconSize.medium.points, x: slot.x, color: palette.cgColor(.accent), size: size,
                grid: grid, in: cg)
        }
        for (part, spec) in [(Part.reason, reason), (.container, container), (.detail, detail)] {
            if let spec, let slot = slots[part] {
                words(spec, slot: slot, size: size, grid: grid, palette: palette, in: cg)
            }
        }
        if let slot = slots[.dirty] {
            let side = GMStatusDotTokens.smallSize
            cg.setFillColor(palette.cgColor(.textDim))
            let top = grid.y((size.height - side) / 2)
            cg.fillEllipse(in: CGRect(x: grid.x(slot.x), y: top, width: side, height: side))
        }
        if let slot = slots[.folder], let folder, let laid = placed.folder {
            // `text-align: right` while it fits; cut text starts at the left, as CSS start-aligns an overflowing line.
            let cut = folder.layout(width: nil).width > slot.width + 0.01
            let x = cut ? slot.x : slot.x + max(0, slot.width - laid.width)
            let colors = [GMColorToken.textFaint, .textFaint, .accent].map { palette.cgColor($0) }
            rich(laid.line, line: folder.line, x: x, slot: slot, colors: colors, size: size, grid: grid, in: cg)
        }
        if let slot = slots[.keys], let keys {
            kbd(keys, slot: slot, centered: false, size: size, grid: grid, palette: palette, in: cg)
        }
    }

    @MainActor
    private func paintLead(
        _ lead: Lead, slot: Slot, size: CGSize, grid: Grid, palette: Palette, in cg: CGContext
    ) {
        switch lead {
        case .prefix(let spec):
            kbd(spec, slot: slot, centered: true, size: size, grid: grid, palette: palette, in: cg)
        case .badge(let spec, let tone):
            let side = GMSymbolBadgeTokens.size
            let box = CGRect(x: grid.x(slot.x), y: grid.y((size.height - side) / 2), width: side, height: side)
            let radius = GMSymbolBadgeTokens.radius
            cg.addPath(CGPath(roundedRect: box, cornerWidth: radius, cornerHeight: radius, transform: nil))
            cg.setFillColor(palette.cgColor(tone.color))
            cg.fillPath()
            let layout = spec.layout(width: nil)
            cg.saveGState()
            cg.translateBy(x: box.minX + (side - layout.width) / 2, y: box.minY + (side - spec.line.height) / 2)
            NTextEngine.draw(
                layout, line: spec.line, color: palette.cgColor(spec.tone), strike: nil, scale: grid.scale, in: cg)
            cg.restoreGState()
        case .fileIcon(let view):
            let points = NIconSize.normal.points
            let color: CGColor? = if case .mask(_, let tone) = view { palette.cgColor(tone) } else { nil }
            let image = NFileIconImages.image(view, points: points, scale: grid.scale, color: color)
            picture(image, points: points, x: slot.x, size: size, grid: grid, in: cg)
        case .icon(let name):
            let tone: GMColorToken = item.disabled ? .textFaint : .textDim
            icon(name, points: NIconSize.normal.points, x: slot.x, color: palette.cgColor(tone), size: size,
                grid: grid, in: cg)
        }
    }

    /// A stroke icon, its color the row's `currentColor` or its own.
    @MainActor
    private func icon(
        _ name: GMIconName, points: CGFloat, x: CGFloat, color: CGColor, size: CGSize, grid: Grid, in cg: CGContext
    ) {
        let lineWidth = name == .more ? GMIconStroke.heavy : NIconStroke.normal.width
        let key = NIconImages.Key(name: name, points: points, lineWidth: lineWidth, scale: grid.scale, color: color)
        picture(NIconImages.image(key, color: color), points: points, x: x, size: size, grid: grid, in: cg)
    }

    /// A square picture centered on the row, on whole device pixels like WebKit's images.
    @MainActor
    private func picture(_ image: CGImage?, points: CGFloat, x: CGFloat, size: CGSize, grid: Grid, in cg: CGContext) {
        guard let image else {
            return
        }
        let top = grid.y((size.height - points) / 2)
        cg.saveGState()
        cg.translateBy(x: grid.x(x), y: top + points)
        cg.scaleBy(x: 1, y: -1)
        cg.draw(image, in: CGRect(x: 0, y: 0, width: points, height: points))
        cg.restoreGState()
    }

    /// A plain text in its slot, centered on the row, cut with an ellipsis when the slot is narrower.
    @MainActor
    private func words(_ spec: NTextSpec, slot: Slot, size: CGSize, grid: Grid, palette: Palette, in cg: CGContext) {
        let layout = spec.layout(width: slot.width)
        let top = (size.height - spec.line.height) / 2
        let shift = grid.shift
        cg.saveGState()
        cg.clip(to: CGRect(x: shift.width + slot.x, y: 0, width: slot.width, height: size.height))
        cg.translateBy(x: shift.width + slot.x, y: shift.height + top)
        NTextEngine.draw(
            layout, line: spec.line, color: palette.cgColor(spec.tone), strike: nil, scale: grid.scale, in: cg,
            phase: shift.height + top)
        cg.restoreGState()
    }

    /// The title or folder line at `x`, clipped to its slot.
    @MainActor
    private func rich(
        _ ctLine: CTLine, line: NLineBox, x: CGFloat, slot: Slot, colors: [CGColor], size: CGSize, grid: Grid,
        in cg: CGContext
    ) {
        let top = (size.height - line.height) / 2
        let shift = grid.shift
        cg.saveGState()
        cg.clip(to: CGRect(x: shift.width + slot.x, y: 0, width: slot.width, height: size.height))
        cg.translateBy(x: shift.width + x, y: shift.height + top)
        NPaletteRich.draw(ctLine, line: line, colors: colors, scale: grid.scale, phase: shift.height + top, in: cg)
        cg.restoreGState()
    }

    /// A `<kbd>`: the key color in a rounded box with a 1 point strong border on whole device pixels, its text
    /// after the padding (centered for a help prefix).
    @MainActor
    private func kbd(
        _ spec: NTextSpec, slot: Slot, centered: Bool, size: CGSize, grid: Grid, palette: Palette, in cg: CGContext
    ) {
        let border = Self.kbdBorder
        let height = spec.line.height + 2 * border
        let top = (size.height - height) / 2
        let left = grid.x(slot.x)
        let box = CGRect(
            x: left, y: grid.y(top), width: grid.x(slot.x + slot.width) - left,
            height: grid.y(top + height) - grid.y(top))
        let radius = GMRadius.small
        let outer = CGPath(roundedRect: box, cornerWidth: radius, cornerHeight: radius, transform: nil)
        cg.addPath(outer)
        cg.setFillColor(palette.cgColor(.panelAlt))
        cg.fillPath()
        cg.addPath(outer)
        cg.addPath(
            CGPath(
                roundedRect: box.insetBy(dx: border, dy: border), cornerWidth: radius - border,
                cornerHeight: radius - border, transform: nil))
        cg.setFillColor(palette.cgColor(.borderStrong))
        cg.fillPath(using: .evenOdd)
        let layout = spec.layout(width: nil)
        let inset = GMSpace.s3 + border
        let room = slot.width - 2 * inset
        let x = slot.x + inset + (centered ? max(0, (room - layout.width) / 2) : 0)
        let shift = grid.shift
        cg.saveGState()
        cg.translateBy(x: shift.width + x, y: shift.height + top + border)
        NTextEngine.draw(
            layout, line: spec.line, color: palette.cgColor(spec.tone), strike: nil, scale: grid.scale, in: cg,
            phase: shift.height + top + border)
        cg.restoreGState()
    }
}
