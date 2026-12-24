import NibtreeTokens
import SwiftUI

/// What a media view's card draws for a file of another kind: a large file icon, the name and the details, as the
/// `.binary` rules of MediaView.svelte have them.
struct NMediaCardLook: Sendable {
    let name: NTextSpec
    /// Nil without details, which then take no room.
    let info: NTextSpec?
    /// Where the layout put the words, for the canvas.
    let placed = NMediaCardPlaced()

    static let icon = NIconSize.giant.points

    @MainActor
    init(name: String, info: String) {
        self.name = Self.spec(name, size: nil, weight: GMFontWeight.semibold, tone: .text)
        self.info = info.isEmpty ? nil : Self.spec(info, size: GMFontSize.small, weight: nil, tone: .textDim)
    }

    /// The words of an `NText`.
    @MainActor
    private static func spec(_ text: String, size: CGFloat?, weight: Font.Weight?, tone: GMColorToken) -> NTextSpec {
        let style = GMTextStyles.body
        let font = NTypography.FontKey(style, size: size, weight: weight)
        return NTextSpec(
            text: text, font: font, kerning: style.letterSpacing * font.size, tabular: false, truncate: false,
            line: NTextMetrics.lineBox(font, lineHeight: style.lineHeight), tone: tone, strike: false, keepsWords: true)
    }

    /// Words that fit stand in the middle. Longer ones wrap in all of the room, from its left edge.
    @MainActor
    static func lines(_ spec: NTextSpec, room: CGFloat?) -> (layout: NTextEngine.Layout, left: CGFloat) {
        let whole = spec.layout(width: nil)
        guard let room else {
            return (whole, 0)
        }
        return whole.width <= room ? (whole, (room - whole.width) / 2) : (spec.layout(width: room), 0)
    }

    @MainActor
    func draw(palette: Palette, scale: CGFloat, in cg: CGContext) {
        // SwiftUI put the canvas on whole device pixels; the words keep the fractions WebKit draws at.
        let origin = placed.origin
        let shift = CGPoint(
            x: origin.x - (origin.x * scale).rounded() / scale, y: origin.y - (origin.y * scale).rounded() / scale)
        drawIcon(width: placed.width, shift: shift, palette: palette, scale: scale, in: cg)
        for line in placed.words {
            cg.saveGState()
            cg.translateBy(x: line.left + shift.x, y: line.top + shift.y)
            NTextEngine.draw(
                line.layout, line: line.spec.line, color: palette.cgColor(line.spec.tone), strike: nil, scale: scale,
                in: cg, phase: line.top + shift.y)
            cg.restoreGState()
        }
    }

    private func drawIcon(width: CGFloat, shift: CGPoint, palette: Palette, scale: CGFloat, in cg: CGContext) {
        let (points, tone) = (Self.icon, palette.cgColor(.textFaint))
        let key = NIconImages.Key(
            name: .file, points: points, lineWidth: NIconStroke.normal.width, scale: scale, color: tone)
        guard let image = NIconImages.image(key, color: tone) else {
            return
        }
        // WebKit puts an SVG on whole device pixels.
        let snap = { (value: CGFloat) in (value * scale).rounded() / scale }
        cg.saveGState()
        cg.translateBy(x: snap((width - points) / 2 + shift.x), y: snap(shift.y) + points)
        cg.scaleBy(x: 1, y: -1)
        cg.draw(image, in: CGRect(x: 0, y: 0, width: points, height: points))
        cg.restoreGState()
    }
}

final class NMediaCardPlaced: @unchecked Sendable {
    struct Words {
        let spec: NTextSpec
        let layout: NTextEngine.Layout
        let left, top: CGFloat
    }

    /// Where the canvas is, fractions kept.
    var origin = CGPoint.zero
    var width: CGFloat = 0
    var words: [Words] = []
}

/// The icon, the name and the details in one canvas: three views cost three times as much. It takes the width on offer
/// and is as high as they are.
struct NMediaCardWords: View {
    let look: NMediaCardLook

    var body: some View {
        let look = look
        NMediaCardFrame(look: look) {
            Canvas(opaque: false, rendersAsynchronously: false) { context, _ in
                MainActor.assumeIsolated {
                    let palette = context.environment.nibtreePalette
                    let scale = max(1, context.environment.displayScale)
                    context.withCGContext { cg in
                        look.draw(palette: palette, scale: scale, in: cg)
                    }
                }
            }
        }
        .accessibilityLabel([look.name.text, look.info?.text ?? ""].filter { !$0.isEmpty }.joined(separator: ", "))
    }
}

private struct NMediaCardFrame: Layout {
    let look: NMediaCardLook

    @MainActor
    private func words(room: CGFloat?) -> [NMediaCardPlaced.Words] {
        var top = NMediaCardLook.icon
        return [look.name, look.info].compactMap { $0 }.map { spec in
            let (layout, left) = NMediaCardLook.lines(spec, room: room)
            top += GMMediaViewTokens.infoGap
            defer { top += CGFloat(layout.lines.count) * spec.line.height }
            return NMediaCardPlaced.Words(spec: spec, layout: layout, left: left, top: top)
        }
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let room = proposal.width.flatMap { $0.isFinite ? $0 : nil }
        return MainActor.assumeIsolated {
            let words = words(room: room)
            let height = words.last.map { $0.top + CGFloat($0.layout.lines.count) * $0.spec.line.height }
            let widest = words.map(\.layout.width).max() ?? 0
            return CGSize(
                width: room ?? max(NMediaCardLook.icon, widest), height: height ?? NMediaCardLook.icon)
        }
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        look.placed.origin = bounds.origin
        look.placed.width = bounds.width
        let lines = MainActor.assumeIsolated { words(room: bounds.width) }
        look.placed.words = lines
        // A word longer than the room passes it: the canvas gets as much, as it does not draw outside itself.
        let widest = lines.reduce(bounds.width) { max($0, $1.left + $1.layout.width) }
        subviews.first?.place(
            at: bounds.origin, anchor: .topLeading,
            proposal: ProposedViewSize(width: widest.rounded(.up) + 1, height: bounds.height))
    }
}
