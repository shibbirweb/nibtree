import NibtreeTokens
import SwiftUI

/// Everything a strip of sessions draws, worked out from its props as SessionTabs.svelte's classes do.
struct NSessionTabsLook: Sendable {
    /// How far a name may pass its room and still be drawn whole (rounding of summed widths).
    static let fitSlack: CGFloat = 0.01

    let icons: [GMIconName]
    let tones: [GMColorToken]
    let names: [NTextSpec]
    let selected: Int?
    let plan: NSessionTabsPlan
    let placed = NSessionTabsPlaced()

    @MainActor
    init(sessions: [NSession], value: String?, closable: Bool) {
        let font = NTypography.FontKey(GMTextStyles.body, size: GMFontSize.small)
        let line = NTextMetrics.lineBox(font, lineHeight: nil)
        icons = sessions.map(\.icon)
        tones = sessions.map { ($0.tone ?? .dim).token }
        names = sessions.map { session in
            NTextSpec(
                text: session.name, font: font, kerning: 0, tabular: false, truncate: true, line: line, tone: .textDim,
                strike: false)
        }
        selected = sessions.firstIndex { $0.key == value }
        plan = NSessionTabsPlan(
            names: names.map { NTextMetrics.width(of: $0.text, font: $0.font, kerning: 0) }, closable: closable)
    }

    /// The strip scrolled `offset` to the left, with the pointer on `hovered`.
    @MainActor
    func draw(
        hovered: NSessionTabsPlan.Hit?, offset: CGFloat, size: CGSize, palette: Palette, scale: CGFloat,
        in cg: CGContext
    ) {
        let line = NSessionTabsPlan.line
        cg.setFillColor(palette.cgColor(.border))
        cg.fill(CGRect(x: 0, y: size.height - line, width: size.width, height: line))
        // SwiftUI put the canvas on a whole device pixel; the sessions are drawn from the strip's exact place.
        let pixel = { (value: CGFloat) in (value * scale).rounded() / scale }
        let origin = placed.origin
        let shift = CGPoint(x: origin.x - pixel(origin.x) - offset, y: origin.y - pixel(origin.y))
        let snapped = { (box: CGRect) -> CGRect in
            let (left, top) = (pixel(box.minX + shift.x), pixel(box.minY + shift.y))
            return CGRect(
                x: left, y: top, width: pixel(box.maxX + shift.x) - left, height: pixel(box.maxY + shift.y) - top)
        }
        for (index, tab) in plan.tabs.enumerated() {
            let box = snapped(tab.box)
            guard box.maxX > 0, box.minX < size.width else {
                continue
            }
            let hot = hovered?.index == index
            let lit = hot || index == selected
            if hot {
                cg.setFillColor(palette.cgColor(.hover))
                cg.fill(box)
            }
            if index == selected {
                let bar = GMSessionTabsTokens.indicator
                cg.setFillColor(palette.cgColor(.accent))
                cg.fill(CGRect(x: box.minX, y: box.maxY - bar, width: box.width, height: bar))
            }
            Self.draw(icons[index], at: snapped(tab.icon).origin, color: palette.cgColor(tones[index]), scale: scale,
                in: cg)
            draw(names[index], of: tab, shift: shift, color: palette.cgColor(lit ? .text : .textDim), scale: scale,
                in: cg)
            if lit, let close = tab.close {
                let over = hot && hovered?.close == true
                if over {
                    let square = snapped(close)
                    let radius = min(GMSessionTabsTokens.closeRadius, square.width / 2)
                    cg.addPath(CGPath(roundedRect: square, cornerWidth: radius, cornerHeight: radius, transform: nil))
                    cg.setFillColor(palette.cgColor(.hover))
                    cg.fillPath()
                }
                let side = GMIconSize.small
                let cross = CGRect(x: close.midX - side / 2, y: close.midY - side / 2, width: side, height: side)
                Self.draw(.x, at: snapped(cross).origin, color: palette.cgColor(over ? .text : .textDim), scale: scale,
                    in: cg)
            }
        }
    }

    @MainActor
    private func draw(
        _ name: NTextSpec, of tab: NSessionTabsPlan.Tab, shift: CGPoint, color: CGColor, scale: CGFloat,
        in cg: CGContext
    ) {
        let full = NTextMetrics.width(of: name.text, font: name.font, kerning: 0)
        let layout = name.layout(width: full > tab.nameWidth + Self.fitSlack ? tab.nameWidth : nil)
        let top = shift.y + tab.icon.midY - name.line.height / 2
        cg.saveGState()
        cg.translateBy(x: shift.x + tab.nameLeft, y: top)
        NTextEngine.draw(layout, line: name.line, color: color, strike: nil, scale: scale, in: cg, phase: top)
        cg.restoreGState()
    }

    private static func draw(_ icon: GMIconName, at corner: CGPoint, color: CGColor, scale: CGFloat, in cg: CGContext) {
        let points = GMIconSize.small
        let stroke = icon == .more ? GMIconStroke.heavy : NIconStroke.normal.width
        let key = NIconImages.Key(name: icon, points: points, lineWidth: stroke, scale: scale, color: color)
        guard let image = NIconImages.image(key, color: color) else {
            return
        }
        cg.saveGState()
        // The canvas's y runs down, a bitmap's up.
        cg.translateBy(x: corner.x, y: corner.y + points)
        cg.scaleBy(x: 1, y: -1)
        cg.draw(image, in: CGRect(x: 0, y: 0, width: points, height: points))
        cg.restoreGState()
    }
}

/// Where the strip was placed, fractions kept; set by its frame.
final class NSessionTabsPlaced: @unchecked Sendable {
    var origin = CGPoint.zero
}

/// The strip's size: the width on offer, like a CSS block, or its sessions' in a row; always the token's height. It
/// tells the strip's core how far there is to scroll.
struct NSessionTabsFrame: Layout {
    let look: NSessionTabsLook
    let core: NTabStripCore
    let keys: [String]

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let offer = proposal.width.flatMap { $0.isFinite ? $0 : nil }
        return CGSize(width: offer ?? look.plan.width, height: GMSessionTabsTokens.height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        look.placed.origin = bounds.origin
        // Unlike a TabStrip, the web's strip does not bring the selected session into view.
        core.placed(
            ids: keys, boxes: look.plan.tabs.map(\.box), width: bounds.width, content: look.plan.width, active: nil,
            scrolls: true)
        subviews.first?.place(at: bounds.origin, anchor: .topLeading, proposal: ProposedViewSize(bounds.size))
    }
}
