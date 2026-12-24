import NibtreeTokens
import SwiftUI

/// The inside of a split dialog: the title over the side column, and the content's head over the content.
struct NDialogSplit: Layout {
    let look: NDialogLook
    /// The canvas draws the title.
    let drawsTitle: Bool
    let placed: NDialogPlaced

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        proposal.replacingUnspecifiedDimensions(by: .zero)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let border = NDialogLook.border
        let inside = bounds.insetBy(dx: border, dy: border)
        let insets = look.navInsets
        let left = inside.minX + insets.leading
        let width = GMSplitDialogTokens.navWidth - insets.leading - insets.trailing
        var y = inside.minY + insets.top
        // The title's margin: `0 var(--space-4) var(--space-6)`.
        let room = CGPoint(x: left + GMSpace.s4, y: y)
        if drawsTitle {
            let title = NDialogFlow.title(look, at: room, width: width - 2 * GMSpace.s4)
            placed.places = NDialogPlaces(title: title.offsetBy(dx: -bounds.minX, dy: -bounds.minY))
            y = title.maxY
        } else if let title = NDialogPart.range(.title, in: subviews).first {
            placed.places = NDialogPlaces()
            let offer = ProposedViewSize(width: width - 2 * GMSpace.s4, height: nil)
            subviews[title].place(at: room, anchor: .topLeading, proposal: offer)
            y += subviews[title].sizeThatFits(offer).height
        }
        y += GMSpace.s6 + GMSpace.s1
        let bottom = inside.maxY - insets.bottom
        place(
            subviews[NDialogPart.range(.sidebar, in: subviews)], gap: GMSpace.s1,
            in: CGRect(x: left, y: y, width: width, height: max(0, bottom - y)))
        let start = inside.minX + GMSplitDialogTokens.navWidth
        let (head, body) = (NDialogPart.range(.head, in: subviews), NDialogPart.range(.body, in: subviews))
        // The head stands right before the content.
        let views = head.isEmpty ? body : head.lowerBound..<max(head.upperBound, body.upperBound)
        place(
            subviews[views], gap: 0,
            in: CGRect(x: start, y: inside.minY, width: max(0, inside.maxX - start), height: inside.height))
    }

    private func place(_ views: LayoutSubviews, gap: CGFloat, in box: CGRect) {
        let column = NStackLayout(axis: .vertical, spacing: gap, align: .stretch, justify: .start, fills: true)
        var sizes = column.makeCache(subviews: views)
        column.placeSubviews(in: box, proposal: ProposedViewSize(box.size), subviews: views, cache: &sizes)
    }
}

/// The dialog's box and shadow, its title, the split dialog's side column and the lines, in one canvas. It reaches past
/// the box by the shadow, and reads the title to VoiceOver when it draws it.
struct NDialogFace: View {
    let look: NDialogLook
    let drawsTitle: Bool
    let shadow: GMShadow
    let placed: NDialogPlaced

    /// How far a shadow reaches past the box.
    static func reach(_ shadow: GMShadow) -> CGFloat { shadow.blur + abs(shadow.y) }

    var body: some View {
        let face = self
        Canvas(opaque: false, rendersAsynchronously: false) { context, size in
            MainActor.assumeIsolated {
                let palette = context.environment.nibtreePalette
                let scale = max(1, context.environment.displayScale)
                context.withCGContext { cg in
                    face.draw(size: size, palette: palette, scale: scale, in: cg)
                }
            }
        }
        .accessibilityLabel(look.title.text)
        .accessibilityAddTraits(.isHeader)
        .accessibilityHidden(!drawsTitle)
    }

    private func draw(size: CGSize, palette: Palette, scale: CGFloat, in cg: CGContext) {
        let reach = Self.reach(shadow)
        let box = CGRect(x: reach, y: reach, width: size.width - 2 * reach, height: size.height - 2 * reach)
        NPopupBox.draw(box, radius: look.radius, shadow: shadow, palette: palette, in: cg)
        cg.translateBy(x: reach, y: reach)
        let border = NDialogLook.border
        if look.variant == .split {
            cg.saveGState()
            cg.addPath(NDialogInside(radius: look.radius).path(in: CGRect(origin: .zero, size: box.size)).cgPath)
            cg.clip()
            let nav = CGRect(
                x: border, y: border, width: GMSplitDialogTokens.navWidth, height: box.height - 2 * border)
            cg.setFillColor(palette.cgColor(.panelAlt))
            cg.fill(nav)
            cg.setFillColor(palette.cgColor(.borderStrong))
            cg.fill(CGRect(x: nav.maxX - border, y: border, width: border, height: nav.height))
            cg.restoreGState()
        }
        // SwiftUI rounds the canvas to a device pixel; the title goes at the exact place, lines on whole pixels.
        let origin = placed.origin
        let phase = CGPoint(
            x: origin.x - (origin.x * scale).rounded() / scale, y: origin.y - (origin.y * scale).rounded() / scale)
        cg.setFillColor(palette.cgColor(.borderStrong))
        for line in placed.places.lines {
            let top = ((line + phase.y) * scale).rounded() / scale
            cg.fill(CGRect(x: border, y: top, width: box.width - 2 * border, height: border))
        }
        guard let title = placed.places.title else {
            return
        }
        cg.translateBy(x: title.minX + phase.x, y: title.minY + phase.y)
        NTextEngine.draw(
            look.title.layout(width: title.width), line: look.title.line, color: palette.cgColor(look.title.tone),
            strike: nil, scale: scale, in: cg)
    }
}
