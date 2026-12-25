import NibtreeTokens
import SwiftUI

/// Everything a format toolbar draws, as FormatToolbar.svelte's rules do.
struct NFormatToolbarLook: Sendable {
    /// `.tool:disabled`'s `opacity: 0.4`.
    static let disabledOpacity: CGFloat = 0.4

    let items: [NFormatTool?]
    let placed = NFormatToolbarPlaced()

    /// The tool at `index`; nil for a divider, or when the items changed and it is gone.
    func tool(at index: Int?) -> NFormatTool? {
        guard let index, items.indices.contains(index) else {
            return nil
        }
        return items[index]
    }

    /// The tool whose box holds `spot`, a disabled one too, for its tooltip.
    func index(at spot: CGPoint) -> Int? {
        placed.plan.frames.firstIndex { $0.contains(spot) }.flatMap { tool(at: $0) == nil ? nil : $0 }
    }

    /// Whether the keyboard passes over the item at `index`.
    func skips(_ index: Int) -> Bool {
        tool(at: index)?.disabled ?? true
    }

    /// The tool the keyboard is on: `current`, or the first one that works when that one does not.
    func focus(_ current: Int) -> Int? {
        skips(current) ? items.indices.first { !skips($0) } : current
    }

    /// `lit` are the tools pointed at or with the keyboard's focus.
    @MainActor
    func draw(lit: [Int?], size: CGSize, palette: Palette, scale: CGFloat, in cg: CGContext) {
        cg.setFillColor(palette.cgColor(.panel))
        cg.fill(CGRect(origin: .zero, size: size))
        let line = NFormatToolbarPlan.line
        cg.setFillColor(palette.cgColor(.border))
        cg.fill(CGRect(x: 0, y: size.height - line, width: size.width, height: line))
        for (index, frame) in placed.plan.frames.enumerated() where items.indices.contains(index) {
            if let tool = items[index] {
                draw(tool, in: frame, lit: lit.contains(index) && !tool.disabled, palette: palette, scale: scale, cg)
            } else {
                cg.setFillColor(palette.cgColor(.borderStrong))
                cg.fill(Self.snapped(frame, scale: scale))
            }
        }
    }

    @MainActor
    private func draw(
        _ tool: NFormatTool, in frame: CGRect, lit: Bool, palette: Palette, scale: CGFloat, _ cg: CGContext
    ) {
        if lit {
            let radius = GMRadius.small
            let box = Self.snapped(frame, scale: scale)
            cg.addPath(CGPath(roundedRect: box, cornerWidth: radius, cornerHeight: radius, transform: nil))
            cg.setFillColor(palette.cgColor(.hover))
            cg.fillPath()
        }
        let color = palette.cgColor(lit ? .text : .textDim)
        let left = frame.midX - NFormatToolbarPlan.contentWidth(tool) / 2
        cg.saveGState()
        if tool.disabled {
            cg.setAlpha(Self.disabledOpacity)
        }
        Self.icon(
            tool.icon, points: NFormatToolbarPlan.icon, left: left, middle: frame.midY, color: color, scale: scale,
            in: cg)
        if tool.menu {
            Self.icon(
                .chevronDown, points: NFormatToolbarPlan.chevron,
                left: left + NFormatToolbarPlan.icon + NFormatToolbarPlan.gap, middle: frame.midY, color: color,
                scale: scale, in: cg)
        }
        cg.restoreGState()
    }

    private static func icon(
        _ name: GMIconName, points: CGFloat, left: CGFloat, middle: CGFloat, color: CGColor, scale: CGFloat,
        in cg: CGContext
    ) {
        // As in NIcon, the dotted "more" icon has a line weight of its own.
        let lineWidth = name == .more ? GMIconStroke.heavy : NIconStroke.normal.width
        let key = NIconImages.Key(name: name, points: points, lineWidth: lineWidth, scale: scale, color: color)
        guard let image = NIconImages.image(key, color: color) else {
            return
        }
        // WebKit puts an SVG on whole device pixels. A bitmap's y runs up, the context's down.
        let pixel = { (value: CGFloat) in (value * scale).rounded() / scale }
        cg.saveGState()
        cg.translateBy(x: pixel(left), y: pixel(middle - points / 2) + points)
        cg.scaleBy(x: 1, y: -1)
        cg.draw(image, in: CGRect(x: 0, y: 0, width: points, height: points))
        cg.restoreGState()
    }

    /// The box on whole device pixels, as WebKit paints it.
    private static func snapped(_ box: CGRect, scale: CGFloat) -> CGRect {
        let pixel = { (value: CGFloat) in (value * scale).rounded() / scale }
        let (left, top) = (pixel(box.minX), pixel(box.minY))
        return CGRect(x: left, y: top, width: pixel(box.maxX) - left, height: pixel(box.maxY) - top)
    }
}

/// Where the frame put the items at the width it got.
final class NFormatToolbarPlaced: @unchecked Sendable {
    var plan = NFormatToolbarPlan(items: [], width: nil)
}

/// Where the toolbar is in its window, for the menu of a tool that opens one.
@MainActor
final class NFormatToolbarSpot {
    var corner = CGPoint.zero
}

/// The toolbar's size: the width on offer, like a CSS block, or its tools' on one line; as tall as its lines.
struct NFormatToolbarFrame: Layout {
    let look: NFormatToolbarLook

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let offer = proposal.width.flatMap { $0.isFinite ? $0 : nil }
        return NFormatToolbarPlan(items: look.items, width: offer).size
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        look.placed.plan = NFormatToolbarPlan(items: look.items, width: bounds.width)
        subviews.first?.place(at: bounds.origin, anchor: .topLeading, proposal: ProposedViewSize(bounds.size))
    }
}
