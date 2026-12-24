import NibtreeTokens
import SwiftUI

/// Everything a menu bar draws, laid out as MenuBar.svelte's `.menu-bar` and `.name` rules do. The names never shrink
/// or wrap: in a bar too narrow for them they go on past its end.
struct NMenuBarLook: Sendable {
    /// The panel's `border-bottom: 1px solid`.
    static let line: CGFloat = 1

    let surface: NMenuBarSurface
    let names: [NTextSpec]
    /// Each name's box, from the bar's top left corner.
    let frames: [CGRect]
    /// As wide as the names and the bar's padding.
    let naturalWidth: CGFloat
    let placed = NMenuBarPlaced()

    @MainActor
    init(menus: [NMenuBarMenu], surface: NMenuBarSurface) {
        self.surface = surface
        names = menus.map { menu in
            let font = NTypography.FontKey(GMTextStyles.body, weight: menu.strong ? GMFontWeight.bold : nil)
            return NTextSpec(
                text: menu.label, font: font, kerning: 0, tabular: false, truncate: false,
                line: NTextMetrics.lineBox(font, lineHeight: nil), tone: .text, strike: false)
        }
        // The names are centered in the room above the line.
        let room = GMMenuBarTokens.height - (surface == .panel ? Self.line : 0)
        let top = (room - GMMenuBarTokens.itemHeight) / 2
        var x = GMMenuBarTokens.paddingX
        var frames: [CGRect] = []
        for name in names {
            let words = NTextMetrics.width(of: name.text, font: name.font, kerning: 0)
            let width = words + 2 * GMMenuBarTokens.itemPaddingX
            frames.append(CGRect(x: x, y: top, width: width, height: GMMenuBarTokens.itemHeight))
            x += width + GMMenuBarTokens.gap
        }
        self.frames = frames
        naturalWidth = (frames.last?.maxX ?? GMMenuBarTokens.paddingX) + GMMenuBarTokens.paddingX
    }

    /// The name at `spot` from the bar's corner, if any.
    func index(at spot: CGPoint) -> Int? {
        frames.firstIndex { $0.contains(spot) }
    }

    /// Where a key moves the focus along the bar; nil for the keys that open the focused name's menu.
    static func move(for key: KeyEquivalent) -> NRoving.Key? {
        switch key {
        case .leftArrow: .previous
        case .rightArrow: .next
        case .home: .first
        case .end: .last
        default: nil
        }
    }

    /// `lit` are the names pointed at or with the keyboard's focus; the open one's color wins.
    @MainActor
    func draw(open: Int?, lit: [Int?], palette: Palette, scale: CGFloat, in cg: CGContext) {
        let pixel = { (value: CGFloat) in (value * scale).rounded() / scale }
        if surface == .panel {
            let (width, height) = (placed.width, GMMenuBarTokens.height)
            cg.setFillColor(palette.cgColor(.panel))
            cg.fill(CGRect(x: 0, y: 0, width: width, height: height))
            cg.setFillColor(palette.cgColor(.border))
            cg.fill(CGRect(x: 0, y: height - Self.line, width: width, height: Self.line))
        }
        // SwiftUI put the canvas on a whole device pixel; the names are drawn from the bar's exact place.
        let origin = placed.origin
        let shift = CGPoint(x: origin.x - pixel(origin.x), y: origin.y - pixel(origin.y))
        for (index, spec) in names.enumerated() {
            let frame = frames[index].offsetBy(dx: shift.x, dy: shift.y)
            if index == open || lit.contains(index) {
                let (left, top) = (pixel(frame.minX), pixel(frame.minY))
                let box = CGRect(x: left, y: top, width: pixel(frame.maxX) - left, height: pixel(frame.maxY) - top)
                let radius = min(GMMenuBarTokens.itemRadius, box.width / 2, box.height / 2)
                cg.addPath(CGPath(roundedRect: box, cornerWidth: radius, cornerHeight: radius, transform: nil))
                cg.setFillColor(palette.cgColor(index == open ? .selected : .hover))
                cg.fillPath()
            }
            let layout = spec.state.layout ?? spec.layout(width: nil)
            spec.state.layout = layout
            let top = frame.midY - spec.line.height / 2
            cg.saveGState()
            cg.translateBy(x: frame.minX + GMMenuBarTokens.itemPaddingX, y: top)
            NTextEngine.draw(
                layout, line: spec.line, color: palette.cgColor(spec.tone), strike: nil, scale: scale, in: cg,
                phase: top)
            cg.restoreGState()
        }
    }
}

/// Where the bar was placed and how wide it is, set by the frame.
final class NMenuBarPlaced: @unchecked Sendable {
    var origin = CGPoint.zero
    var width: CGFloat = 0
}

/// The bar's size: the width on offer, like a CSS block, or its names' in a row; always the token's height. The canvas
/// reaches past a bar too narrow for its names.
struct NMenuBarFrame: Layout {
    let look: NMenuBarLook
    /// The box of the name whose menu is open.
    let opened: CGRect?

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let offer = proposal.width.flatMap { $0.isFinite ? $0 : nil }
        return CGSize(width: offer ?? look.naturalWidth, height: GMMenuBarTokens.height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        look.placed.origin = bounds.origin
        look.placed.width = bounds.width
        subviews.first?.place(
            at: bounds.origin, anchor: .topLeading,
            proposal: ProposedViewSize(width: max(bounds.width, look.naturalWidth), height: bounds.height))
        // The open menu's mark, over its name.
        for mark in subviews.dropFirst() {
            mark.place(
                at: CGPoint(x: bounds.minX + (opened?.minX ?? 0), y: bounds.minY + (opened?.minY ?? 0)),
                anchor: .topLeading, proposal: ProposedViewSize(opened?.size ?? .zero))
        }
    }
}
