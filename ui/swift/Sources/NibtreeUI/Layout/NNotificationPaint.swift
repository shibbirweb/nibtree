import NibtreeTokens
import SwiftUI

/// The notification's box (a balloon's shadow, panel and border, or a row's hover light), its icon, title, dot,
/// source, time and a detail that fits, in one canvas. A balloon's canvas reaches past the box for the shadow.
struct NNotificationFace: View {
    let look: NNotificationLook
    let hovering: Bool

    var body: some View {
        let (look, hovering) = (look, hovering)
        Canvas(opaque: false, rendersAsynchronously: false) { context, _ in
            MainActor.assumeIsolated {
                guard let place = look.state.geometry else {
                    return
                }
                let palette = context.environment.nibtreePalette
                let scale = max(1, context.environment.displayScale)
                context.withCGContext { cg in
                    Self.draw(look, place, hovering: hovering, palette: palette, scale: scale, in: cg)
                }
            }
        }
    }

    @MainActor
    private static func draw(
        _ look: NNotificationLook, _ place: NNotificationGeometry, hovering: Bool, palette: Palette, scale: CGFloat,
        in cg: CGContext
    ) {
        let reach = look.reach
        let box = CGRect(x: reach, y: reach, width: place.size.width, height: place.size.height)
        if look.balloon {
            NPopupBox.draw(box, radius: GMNotificationTokens.radius, palette: palette, in: cg)
        } else if hovering {
            cg.setFillColor(palette.cgColor(.hover))
            cg.fill(box)
        }
        // SwiftUI put the canvas on whole device pixels; the words keep the fractions WebKit draws at.
        let origin = look.state.origin
        let shift = CGSize(
            width: origin.x - (origin.x * scale).rounded() / scale + reach,
            height: origin.y - (origin.y * scale).rounded() / scale + reach)
        let tone = palette.cgColor(look.kind.tone.token)
        let points = look.iconPoints
        let key = NIconImages.Key(
            name: look.kind.icon, points: points, lineWidth: NIconStroke.normal.width, scale: scale, color: tone)
        if let image = NIconImages.image(key, color: tone) {
            let x = ((shift.width + look.border + look.paddingLeft) * scale).rounded() / scale
            let y = ((shift.height + place.top) * scale).rounded() / scale
            cg.saveGState()
            cg.translateBy(x: x, y: y + points)
            cg.scaleBy(x: 1, y: -1)
            cg.draw(image, in: CGRect(x: 0, y: 0, width: points, height: points))
            cg.restoreGState()
        }
        let words = { (layout: NTextEngine.Layout, font: NTypography.FontKey, at: CGPoint, color: GMColorToken) in
            let left = shift.width + at.x
            let top = shift.height + at.y
            cg.saveGState()
            cg.translateBy(x: left, y: top)
            NTextEngine.draw(
                layout, line: NNotificationLook.line(font), color: palette.cgColor(color), strike: nil, scale: scale,
                in: cg, phase: top)
            cg.restoreGState()
        }
        words(place.title, NNotificationLook.titleFont, CGPoint(x: place.bodyX, y: place.top), .text)
        if let dot = place.dot {
            cg.setFillColor(palette.cgColor(.accent))
            cg.fillEllipse(in: dot.offsetBy(dx: shift.width, dy: shift.height))
        }
        if let source = place.source {
            words(source, NNotificationLook.smallFont, CGPoint(x: place.bodyX, y: place.sourceTop), .textDim)
        }
        if let time = place.time {
            words(time, NNotificationLook.smallFont, place.timeAt, .textDim)
        }
        if !look.paragraphs.isEmpty, !look.scrolls {
            let lines = look.detailLines(width: place.bodyWidth)
            cg.saveGState()
            cg.clip(
                to: CGRect(
                    x: shift.width + place.bodyX, y: shift.height + place.detailTop, width: place.bodyWidth,
                    height: place.detailHeight))
            words(
                NTextEngine.Layout(lines: lines, width: place.bodyWidth), NNotificationLook.bodyFont,
                CGPoint(x: place.bodyX, y: place.detailTop), .text)
            cg.restoreGState()
        }
    }
}

/// A detail that may be taller than the token, in a scroll view of its own (`overflow: auto`).
struct NNotificationDetail: View {
    let look: NNotificationLook

    var body: some View {
        let look = look
        ScrollView(.vertical) {
            NNotificationDetailLines(look: look) {
                Canvas(opaque: false, rendersAsynchronously: false) { context, size in
                    MainActor.assumeIsolated {
                        let palette = context.environment.nibtreePalette
                        let scale = max(1, context.environment.displayScale)
                        // Not the body's width: a scroll bar that always shows takes some of it.
                        let width = size.width
                        let lines = look.detailLines(width: width)
                        context.withCGContext { cg in
                            NTextEngine.draw(
                                NTextEngine.Layout(lines: lines, width: width),
                                line: NNotificationLook.line(NNotificationLook.bodyFont),
                                color: palette.cgColor(.text), strike: nil, scale: scale, in: cg)
                        }
                    }
                }
            }
        }
    }
}

/// The scrolled detail's full height for the width on offer.
private struct NNotificationDetailLines: Layout {
    let look: NNotificationLook

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? look.state.geometry?.bodyWidth ?? 0
        let count = MainActor.assumeIsolated { look.detailLines(width: width).count }
        let line = MainActor.assumeIsolated { NNotificationLook.line(NNotificationLook.bodyFont).height }
        return CGSize(width: width, height: CGFloat(count) * line)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        subviews.first?.place(at: bounds.origin, anchor: .topLeading, proposal: ProposedViewSize(bounds.size))
    }
}

/// The notification's room: its geometry's size, the face over it (past it by the shadow's reach), the link, the
/// scrolled detail and the close button where the geometry puts them.
struct NNotificationFrame: Layout {
    let look: NNotificationLook

    private func part(_ subviews: Subviews, _ part: NNotificationPart.Part) -> LayoutSubview? {
        subviews.first { $0[NNotificationPart.self] == part }
    }

    private func geometry(_ width: CGFloat?, _ subviews: Subviews) -> NNotificationGeometry {
        let link = part(subviews, .link)?.sizeThatFits(.unspecified)
        return MainActor.assumeIsolated { look.geometry(width: width, link: link) }
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        geometry(proposal.width.flatMap { $0.isFinite ? $0 : nil }, subviews).size
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let place = geometry(bounds.width, subviews)
        look.state.geometry = place
        look.state.origin = bounds.origin
        let reach = look.reach
        for subview in subviews {
            switch subview[NNotificationPart.self] {
            case .face:
                subview.place(
                    at: CGPoint(x: bounds.minX - reach, y: bounds.minY - reach), anchor: .topLeading,
                    proposal: ProposedViewSize(
                        width: place.size.width + 2 * reach, height: place.size.height + 2 * reach))
            case .link:
                let spot = place.linkAt ?? .zero
                subview.place(
                    at: CGPoint(x: bounds.minX + spot.x, y: bounds.minY + spot.y), anchor: .topLeading,
                    proposal: .unspecified)
            case .detail:
                subview.place(
                    at: CGPoint(x: bounds.minX + place.bodyX, y: bounds.minY + place.detailTop), anchor: .topLeading,
                    proposal: ProposedViewSize(width: place.bodyWidth, height: place.detailHeight))
            case .close:
                let spot = place.closeAt ?? .zero
                let size = NNotificationLook.closeSize
                subview.place(
                    at: CGPoint(x: bounds.minX + spot.x, y: bounds.minY + spot.y), anchor: .topLeading,
                    proposal: ProposedViewSize(width: size, height: size))
            }
        }
    }
}
