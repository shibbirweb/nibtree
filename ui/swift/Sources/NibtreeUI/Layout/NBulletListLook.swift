import NibtreeTokens
import SwiftUI

/// WebKit's `disc` marker, by the rules of its RenderListMarker: sizes come from the font's whole ascent, and the
/// disc sits left of the text by the ascent's two thirds and a fixed padding.
enum NBulletMarker {
    private static let padding = 7

    /// The disc in an item whose text starts at `indent` and whose first baseline is at `baseline`.
    static func rect(
        ascent: Int, baseline: CGFloat, left indent: CGFloat = GMBulletListTokens.indent
    ) -> CGRect {
        let offset = ascent * 2 / 3
        // The disc and its top keep their fractions; only its left edge is on a whole point.
        let part = CGFloat(ascent) * 2 / 3
        let size = (part + 1) / 2
        // The marker's box starts a point further left than its disc.
        let left = indent - CGFloat(offset + padding + 1) + 1
        let top = baseline - CGFloat(ascent) + 3 * (CGFloat(ascent) - part) / 2
        return CGRect(x: left, y: top, width: size, height: size)
    }
}

/// The list's own font and line: code-small size with the airy line height.
@MainActor
enum NBulletType {
    static let font = NTypography.FontKey(GMTextStyles.body, size: GMFontSize.codeSmall)
    static var line: NLineBox { NTextMetrics.lineBox(font, lineHeight: GMLineHeight.airy) }
    static var ascent: Int { Int(NTypography.nsFont(font).ascender.rounded()) }
}

/// Where the list was placed, and each item's laid-out text (plain texts) or first baseline (built items) in it.
final class NBulletState: @unchecked Sendable {
    var origin = CGPoint.zero
    var layouts: [NTextEngine.Layout] = []
    var baselines: [CGFloat] = []
}

/// A bullet list of plain texts, ready to measure and draw.
struct NBulletListLook: Sendable {
    let specs: [NTextSpec]
    let line: NLineBox
    let ascent: Int
    let tone: GMColorToken
    let state = NBulletState()

    @MainActor
    init(texts: [String], tone: GMColorToken) {
        let line = NBulletType.line
        self.line = line
        self.tone = tone
        ascent = NBulletType.ascent
        specs = texts.map { text in
            NTextSpec(
                text: text, font: NBulletType.font, kerning: 0, tabular: false, truncate: false, line: line,
                tone: tone, strike: false)
        }
    }

    /// Each text laid out beside its bullet in a list `width` points wide (nil for one line each).
    @MainActor
    func measure(width: CGFloat?) -> [NTextEngine.Layout] {
        let room = width.map { max(0, $0 - GMBulletListTokens.indent) }
        return specs.map { $0.layout(width: room) }
    }

    func height(_ layouts: [NTextEngine.Layout]) -> CGFloat {
        CGFloat(layouts.reduce(0) { $0 + $1.lines.count }) * line.height
    }

    @MainActor
    func draw(palette: Palette, scale: CGFloat, in cg: CGContext) {
        let origin = state.origin
        let color = palette.cgColor(tone)
        // SwiftUI drew the canvas at a whole device pixel; go back to the exact spot, as `NTextCanvas` does.
        cg.translateBy(
            x: origin.x - (origin.x * scale).rounded() / scale, y: origin.y - (origin.y * scale).rounded() / scale)
        var top: CGFloat = 0
        for layout in state.layouts {
            cg.setFillColor(color)
            cg.fillEllipse(in: NBulletMarker.rect(ascent: ascent, baseline: top + line.baseline))
            cg.saveGState()
            cg.translateBy(x: GMBulletListTokens.indent, y: top)
            // The phase puts each baseline on a whole pixel of the window: a line is 21.25 points high.
            NTextEngine.draw(
                layout, line: line, color: color, strike: nil, scale: scale, in: cg, phase: origin.y + top)
            cg.restoreGState()
            top += CGFloat(layout.lines.count) * line.height
        }
    }
}

/// Every bullet and text of the list in one canvas.
struct NBulletPlain: View {
    let look: NBulletListLook

    var body: some View {
        let look = look
        NBulletPlainFrame(look: look) {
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
    }
}

/// Sizes the list like a CSS block: as wide as offered (or its widest text), its items stacked.
private struct NBulletPlainFrame: Layout {
    let look: NBulletListLook

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width.flatMap { $0.isFinite ? $0 : nil }
        return MainActor.assumeIsolated {
            let layouts = look.measure(width: width)
            let natural = GMBulletListTokens.indent + (layouts.map(\.width).max() ?? 0)
            return CGSize(width: width ?? natural, height: look.height(layouts))
        }
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        MainActor.assumeIsolated {
            look.state.layouts = look.measure(width: bounds.width)
        }
        look.state.origin = bounds.origin
        subviews.first?.place(at: bounds.origin, anchor: .topLeading, proposal: ProposedViewSize(bounds.size))
    }
}
