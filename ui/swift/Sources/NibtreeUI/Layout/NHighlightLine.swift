import CoreText
import NibtreeTokens
import SwiftUI

/// One line of `NHighlightText`, cut with an ellipsis where its room ends.
struct NHighlightLine: View {
    let rich: NPaletteRich
    let tone: GMColorToken
    let placed = NHighlightLinePlaced()

    var body: some View {
        let (rich, tone, placed) = (rich, tone, placed)
        NHighlightLineFrame(rich: rich, placed: placed) {
            Canvas(opaque: false, rendersAsynchronously: false) { context, _ in
                MainActor.assumeIsolated {
                    guard let line = placed.line else {
                        return
                    }
                    let palette = context.environment.nibtreePalette
                    let scale = max(1, context.environment.displayScale)
                    let base = palette.cgColor(tone)
                    // SwiftUI rounds a canvas to a device pixel; the words go where they belong.
                    let origin = placed.origin
                    let shift = CGSize(
                        width: origin.x - (origin.x * scale).rounded() / scale,
                        height: origin.y - (origin.y * scale).rounded() / scale)
                    context.withCGContext { cg in
                        cg.translateBy(x: shift.width, y: shift.height)
                        NPaletteRich.draw(
                            line, line: rich.line, colors: [base, base, palette.cgColor(.accent), base],
                            tint: palette.cgColor(.diffInline), scale: scale, phase: shift.height, in: cg)
                    }
                }
            }
        }
    }
}

final class NHighlightLinePlaced: @unchecked Sendable {
    var origin = CGPoint.zero
    var line: CTLine?
}

private struct NHighlightLineFrame: Layout {
    let rich: NPaletteRich
    let placed: NHighlightLinePlaced

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        guard !rich.isEmpty else {
            return CGSize(width: 0, height: rich.line.height)
        }
        let natural = MainActor.assumeIsolated { rich.layout(width: nil).width }
        return CGSize(width: min(natural, max(0, proposal.width ?? natural)), height: rich.line.height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        placed.origin = bounds.origin
        // Nearly nothing is no room for a letter and its ellipsis.
        let hasRoom = !rich.isEmpty && bounds.width > 1
        MainActor.assumeIsolated { placed.line = hasRoom ? rich.layout(width: bounds.width).line : nil }
        subviews.first?.place(
            at: bounds.origin, anchor: .topLeading,
            proposal: ProposedViewSize(width: bounds.width.rounded(.up) + 1, height: bounds.height))
    }
}
