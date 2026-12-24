import NibtreeTokens
import SwiftUI

extension NMediaCompareLook {
    @MainActor
    func draw(size: CGSize, palette: Palette, scale: CGFloat, in cg: CGContext) {
        if hasBar {
            band(CGRect(x: 0, y: 0, width: size.width, height: barHeight), .panel, palette, cg)
        }
        // SwiftUI put the canvas on whole device pixels; the words keep the fractions WebKit draws at.
        let origin = placed.origin
        cg.translateBy(
            x: origin.x - (origin.x * scale).rounded() / scale, y: origin.y - (origin.y * scale).rounded() / scale)
        for (index, side) in sides.enumerated() {
            let column = body(index, in: size)
            let left = (column.minX * scale).rounded() / scale
            let right = (column.maxX * scale).rounded() / scale
            band(
                CGRect(x: left, y: barHeight, width: right - left, height: GMMediaViewTokens.headHeight), .panelAlt,
                palette, cg)
            if index > 0 {
                cg.setFillColor(palette.cgColor(.borderStrong))
                cg.fill(CGRect(x: left - Self.line, y: barHeight, width: Self.line, height: size.height - barHeight))
            }
            drawHead(side, column: column, palette: palette, scale: scale, in: cg)
            if let message = side.message {
                drawMessage(message, in: column, palette: palette, scale: scale, cg: cg)
            }
        }
    }

    /// A filled band with the border line at its bottom.
    private func band(_ rect: CGRect, _ fill: GMColorToken, _ palette: Palette, _ cg: CGContext) {
        cg.setFillColor(palette.cgColor(fill))
        cg.fill(rect)
        cg.setFillColor(palette.cgColor(.border))
        cg.fill(CGRect(x: rect.minX, y: rect.maxY - Self.line, width: rect.width, height: Self.line))
    }

    @MainActor
    private func drawHead(_ side: Side, column: CGRect, palette: Palette, scale: CGFloat, in cg: CGContext) {
        let info = side.info?.layout(width: nil)
        let words = Self.head(column: column.width, info: info?.width)
        let middle = barHeight + (GMMediaViewTokens.headHeight - Self.line) / 2
        if words.label > 0, !side.label.text.isEmpty {
            let start = column.minX + GMMediaViewTokens.headPaddingX
            let layout = side.label.layout(width: words.label)
            cg.saveGState()
            if layout.width > words.label + 0.01 {
                // Too little room for even one letter and the dots: cut, like the web's `overflow: hidden`.
                cg.clip(
                    to: CGRect(x: start, y: barHeight, width: words.label, height: GMMediaViewTokens.headHeight))
            }
            draw(side.label, layout, at: CGPoint(x: start, y: middle), palette: palette, scale: scale, in: cg)
            cg.restoreGState()
        }
        if let spec = side.info, let info {
            draw(
                spec, info, at: CGPoint(x: column.minX + words.info, y: middle), palette: palette, scale: scale,
                in: cg)
        }
    }

    /// One line of a head, its middle at `point.y`.
    @MainActor
    private func draw(
        _ spec: NTextSpec, _ layout: NTextEngine.Layout, at point: CGPoint, palette: Palette, scale: CGFloat,
        in cg: CGContext
    ) {
        cg.saveGState()
        cg.translateBy(x: point.x, y: point.y - spec.line.height / 2)
        NTextEngine.draw(
            layout, line: spec.line, color: palette.cgColor(spec.tone), strike: nil, scale: scale, in: cg)
        cg.restoreGState()
    }

    /// The words in the file's place, in the middle, each line centered.
    @MainActor
    private func drawMessage(_ spec: NTextSpec, in column: CGRect, palette: Palette, scale: CGFloat, cg: CGContext) {
        let room = max(0, column.width - 2 * Self.messagePadding)
        guard room > 0, !spec.text.isEmpty else {
            return
        }
        let layout = spec.layout(width: room)
        let height = CGFloat(layout.lines.count) * spec.line.height
        cg.saveGState()
        cg.translateBy(x: column.minX + Self.messagePadding, y: column.midY - height / 2)
        NTextEngine.draw(
            layout, line: spec.line, color: palette.cgColor(spec.tone), strike: nil, scale: scale, in: cg,
            centeredIn: room)
        cg.restoreGState()
    }
}

/// The bar's band, the heads with their words, the line between the sides and the messages, in one canvas.
struct NMediaCompareFace: View {
    let look: NMediaCompareLook
    @State private var helped: String?

    var body: some View {
        let look = look
        Canvas(opaque: false, rendersAsynchronously: false) { context, size in
            MainActor.assumeIsolated {
                let palette = context.environment.nibtreePalette
                let scale = max(1, context.environment.displayScale)
                context.withCGContext { cg in
                    look.draw(size: size, palette: palette, scale: scale, in: cg)
                }
            }
        }
        .accessibilityLabel(look.spoken)
        .onContinuousHover { phase in
            if case .active(let point) = phase {
                help(look.help(at: point, in: look.placed.size))
            } else {
                help(nil)
            }
        }
    }

    private func help(_ text: String?) {
        guard text != helped else {
            return
        }
        if let helped {
            NHoverHelpHost.hide(helped)
        }
        if let text {
            NHoverHelpHost.show(text)
        }
        helped = text
    }
}

/// A compare of two images: its one child, which measures the room, gets all of it.
struct NMediaCompareRoom: Layout {
    let look: NMediaCompareLook
    let zoom: Double?

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        look.size(proposal, zoom: zoom)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for subview in subviews {
            subview.place(at: bounds.origin, anchor: .topLeading, proposal: ProposedViewSize(bounds.size))
        }
    }
}

/// The compare's box: the face under all of it, the bar's items when there is a bar, then each side's file.
struct NMediaCompareLayout: Layout {
    let look: NMediaCompareLook
    let zoom: Double?

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        look.size(proposal, zoom: zoom)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        look.placed.origin = bounds.origin
        look.placed.size = bounds.size
        var rest = Array(subviews)[...]
        rest.popFirst()?.place(at: bounds.origin, anchor: .topLeading, proposal: ProposedViewSize(bounds.size))
        if look.hasBar {
            let (x, y) = (GMMediaViewTokens.compareBarPaddingX, GMMediaViewTokens.compareBarPaddingY)
            rest.popFirst()?.place(
                at: CGPoint(x: bounds.minX + x, y: bounds.minY + y), anchor: .topLeading,
                proposal: ProposedViewSize(
                    width: max(0, bounds.width - 2 * x), height: GMButtonTokens.heightTiny))
        }
        for (index, side) in look.sides.enumerated() where side.message == nil {
            let column = look.body(index, in: bounds.size)
            rest.popFirst()?.place(
                at: CGPoint(x: bounds.minX + column.minX, y: bounds.minY + column.minY), anchor: .topLeading,
                proposal: ProposedViewSize(column.size))
        }
    }
}

extension NMediaCompareLook {
    fileprivate func size(_ proposal: ProposedViewSize, zoom: Double?) -> CGSize {
        MainActor.assumeIsolated {
            size(
                width: proposal.width.flatMap { $0.isFinite ? $0 : nil },
                height: proposal.height.flatMap { $0.isFinite ? $0 : nil }, zoom: zoom)
        }
    }
}
