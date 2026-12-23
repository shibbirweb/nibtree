import NibtreeTokens
import SwiftUI

/// One row of a menu as it is drawn. A separator has no label.
struct NMenuRow: Sendable {
    let label: NTextSpec?
    let hint: NTextSpec?
    let opens: Bool
    /// Nil for a row that is no check item.
    let checked: Bool?
    let disabled: Bool
    let danger: Bool
    /// From the top edge inside the menu's border.
    let top: CGFloat
    let height: CGFloat
}

/// A menu's rows laid out, and how they are drawn, from Menu.svelte's rules.
struct NMenuLook: Sendable {
    /// The menu's `1px solid` border.
    static let border: CGFloat = NPopupBox.border
    /// From the menu's edge to its rows: the border and the padding.
    static let inset: CGFloat = border + GMMenuTokens.padding
    /// The rule's `height: 1px`.
    private static let line: CGFloat = 1
    private static let iconSize = NIconSize.normal
    /// `.item:disabled`'s opacity, and the one of a chevron and of a lit row's hint.
    private static let disabledAlpha: CGFloat = 0.45
    private static let softAlpha: CGFloat = 0.8
    /// How far a chevron hangs into the row's padding.
    private static let chevronHang = GMSpace.s2

    let rows: [NMenuRow]
    /// A check item leaves the mark's room on every row, so the labels line up.
    let checks: Bool
    /// The whole menu's, border included.
    let size: CGSize

    @MainActor
    init(items: [NMenuItem]) {
        let font = NTypography.FontKey(GMTextStyles.body)
        let line = NTextMetrics.lineBox(font, lineHeight: nil)
        let words = { (text: String, tone: GMColorToken) in
            NTextSpec(
                text: text, font: font, kerning: 0, tabular: false, truncate: false, line: line, tone: tone,
                strike: false)
        }
        let checks = items.contains { $0.isCheck }
        var rows: [NMenuRow] = []
        var y = GMMenuTokens.padding
        // The margin under the row before: the margins of two separators in a row are one, as in CSS.
        var margin: CGFloat = 0
        var widest: CGFloat = 0
        for item in items {
            guard let text = item.label else {
                y += GMSpace.s2 - margin
                margin = GMSpace.s2
                rows.append(
                    NMenuRow(
                        label: nil, hint: nil, opens: false, checked: nil, disabled: false, danger: false, top: y,
                        height: Self.line))
                y += Self.line + margin
                continue
            }
            margin = 0
            let opens = item.submenu != nil
            var (danger, hint, checked): (Bool, NTextSpec?, Bool?) = (false, nil, nil)
            if case .command(let command) = item {
                danger = command.danger
                hint = command.hint.flatMap { $0.isEmpty ? nil : words($0, .textFaint) }
                checked = command.checked
            }
            let label = words(text, danger ? .danger : .text)
            let icon = opens || checked == true ? Self.iconSize.points : 0
            let tallest = max(text.isEmpty && hint == nil ? 0 : line.height, icon)
            let row = NMenuRow(
                label: label, hint: hint, opens: opens, checked: checked, disabled: !item.canHighlight,
                danger: danger, top: y, height: tallest + 2 * GMMenuTokens.itemPaddingY)
            var width = 2 * GMMenuTokens.itemPaddingX + label.layout(width: nil).width
            width += checks ? GMMenuTokens.checkWidth + GMSpace.s2 : 0
            if opens {
                width += GMMenuTokens.itemGap + Self.iconSize.points - Self.chevronHang
            } else if let hint {
                width += GMMenuTokens.itemGap + hint.layout(width: nil).width
            }
            widest = max(widest, width)
            rows.append(row)
            y += row.height
        }
        self.rows = rows
        self.checks = checks
        size = CGSize(
            width: max(GMMenuTokens.minWidth, widest + 2 * Self.inset),
            height: y + GMMenuTokens.padding + 2 * Self.border)
    }

    /// The item at a point from the top left inside the border, in a menu `width` wide there. None for a separator.
    func row(at spot: CGPoint, width: CGFloat) -> Int? {
        guard spot.x >= GMMenuTokens.padding, spot.x < width - GMMenuTokens.padding else {
            return nil
        }
        return rows.firstIndex { $0.label != nil && spot.y >= $0.top && spot.y < $0.top + $0.height }
    }

    /// Draws the rows in a context whose origin is the top left inside the border, on a whole device pixel; `phase` is
    /// how far past that pixel the menu really starts. `width` is the room inside the border.
    @MainActor
    func draw(lit: Int?, width: CGFloat, phase: CGPoint, palette: Palette, scale: CGFloat, in cg: CGContext) {
        let pixel = { (value: CGFloat) in (value * scale).rounded() / scale }
        let left = phase.x + GMMenuTokens.padding
        let right = phase.x + width - GMMenuTokens.padding
        for (index, row) in rows.enumerated() {
            let top = phase.y + row.top
            guard let label = row.label else {
                let start = pixel(left + GMMenuTokens.separatorInset)
                let end = pixel(right - GMMenuTokens.separatorInset)
                cg.setFillColor(palette.cgColor(.borderStrong))
                cg.fill(CGRect(x: start, y: pixel(top), width: max(0, end - start), height: row.height))
                continue
            }
            let hot = index == lit && !row.disabled
            if hot {
                let box = CGRect(
                    x: pixel(left), y: pixel(top), width: pixel(right) - pixel(left),
                    height: pixel(top + row.height) - pixel(top))
                let radius = min(GMMenuTokens.itemRadius, box.height / 2)
                cg.addPath(CGPath(roundedRect: box, cornerWidth: radius, cornerHeight: radius, transform: nil))
                cg.setFillColor(palette.cgColor(row.danger ? .danger : .accent))
                cg.fillPath()
            }
            let alpha: CGFloat = row.disabled ? Self.disabledAlpha : 1
            let color = palette.cgColor(hot ? .accentText : label.tone)
            let points = Self.iconSize.points
            let iconTop = pixel(top + (row.height - points) / 2)
            var x = left + GMMenuTokens.itemPaddingX
            if checks {
                if row.checked == true {
                    icon(.check, at: CGPoint(x: pixel(x), y: iconTop), color: color, alpha: alpha, scale: scale, in: cg)
                }
                x += GMMenuTokens.checkWidth + GMSpace.s2
            }
            text(label, x: x, top: top, row: row, color: color, alpha: alpha, scale: scale, in: cg)
            let end = right - GMMenuTokens.itemPaddingX
            if row.opens {
                let spot = CGPoint(x: pixel(end + Self.chevronHang - points), y: iconTop)
                icon(.chevronRight, at: spot, color: color, alpha: alpha * Self.softAlpha, scale: scale, in: cg)
            } else if let hint = row.hint {
                text(
                    hint, x: end - hint.layout(width: nil).width, top: top, row: row,
                    color: hot ? color : palette.cgColor(hint.tone), alpha: hot ? Self.softAlpha : alpha,
                    scale: scale, in: cg)
            }
        }
    }

    /// A text centered on its row, at its exact spot across like WebKit's.
    @MainActor
    private func text(
        _ spec: NTextSpec, x: CGFloat, top: CGFloat, row: NMenuRow, color: CGColor, alpha: CGFloat, scale: CGFloat,
        in cg: CGContext
    ) {
        let y = top + (row.height - spec.line.height) / 2
        cg.saveGState()
        cg.setAlpha(alpha)
        cg.translateBy(x: x, y: y)
        NTextEngine.draw(
            spec.layout(width: nil), line: spec.line, color: color, strike: nil, scale: scale, in: cg, phase: y)
        cg.restoreGState()
    }

    @MainActor
    private func icon(
        _ name: GMIconName, at spot: CGPoint, color: CGColor, alpha: CGFloat, scale: CGFloat, in cg: CGContext
    ) {
        let points = Self.iconSize.points
        let key = NIconImages.Key(
            name: name, points: points, lineWidth: NIconStroke.normal.width, scale: scale, color: color)
        guard let image = NIconImages.image(key, color: color) else {
            return
        }
        cg.saveGState()
        cg.setAlpha(alpha)
        cg.translateBy(x: spot.x, y: spot.y + points)
        cg.scaleBy(x: 1, y: -1)
        cg.draw(image, in: CGRect(x: 0, y: 0, width: points, height: points))
        cg.restoreGState()
    }
}
