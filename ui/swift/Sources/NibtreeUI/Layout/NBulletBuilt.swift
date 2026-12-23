import NibtreeTokens
import SwiftUI

/// A bullet list whose items are views: one canvas draws every bullet, under the items.
struct NBulletBuilt<Item, Content: View>: View {
    let items: [Item]
    let content: (Item) -> Content
    @Environment(\.displayScale) private var displayScale

    var body: some View {
        let state = NBulletState()
        let ascent = NBulletType.ascent
        let line = NBulletType.line
        let scale = max(1, displayScale)
        NBulletStack(state: state) {
            Canvas(opaque: false, rendersAsynchronously: false) { context, _ in
                MainActor.assumeIsolated {
                    let color = context.environment.nibtreePalette.cgColor(.text)
                    let origin = state.origin
                    context.withCGContext { cg in
                        cg.translateBy(
                            x: origin.x - (origin.x * scale).rounded() / scale,
                            y: origin.y - (origin.y * scale).rounded() / scale)
                        cg.setFillColor(color)
                        for baseline in state.baselines {
                            cg.fillEllipse(in: NBulletMarker.rect(ascent: ascent, baseline: baseline))
                        }
                    }
                }
            }
            ForEach(items.indices, id: \.self) { index in
                NBulletRow(line: line, scale: scale) {
                    content(items[index])
                }
            }
        }
    }
}

/// The items one under the other, right of the indent. The first subview is the bullets' canvas, over the whole list.
private struct NBulletStack: Layout {
    let state: NBulletState

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width.flatMap { $0.isFinite ? $0 : nil }
        let room = ProposedViewSize(width: width.map { max(0, $0 - GMBulletListTokens.indent) }, height: nil)
        var size = CGSize.zero
        for row in subviews.dropFirst() {
            let taken = row.sizeThatFits(room)
            size.width = max(size.width, taken.width)
            size.height += taken.height
        }
        return CGSize(width: width ?? size.width + GMBulletListTokens.indent, height: size.height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let room = ProposedViewSize(width: max(0, bounds.width - GMBulletListTokens.indent), height: nil)
        var baselines: [CGFloat] = []
        var top: CGFloat = 0
        for row in subviews.dropFirst() {
            let taken = row.dimensions(in: room)
            baselines.append(top + taken[VerticalAlignment.firstTextBaseline])
            row.place(
                at: CGPoint(x: bounds.minX + GMBulletListTokens.indent, y: bounds.minY + top), anchor: .topLeading,
                proposal: room)
            top += taken.height
        }
        state.baselines = baselines
        state.origin = bounds.origin
        subviews.first?.place(at: bounds.origin, anchor: .topLeading, proposal: ProposedViewSize(bounds.size))
    }
}

/// One item's views as CSS inline content: side by side on one baseline, in lines at least as high as the list's own.
private struct NBulletRow: Layout {
    let line: NLineBox
    let scale: CGFloat

    private struct Piece {
        let index: Int
        let x: CGFloat
        /// The baseline from the piece's top.
        let ascent: CGFloat
        let proposal: ProposedViewSize
    }

    private struct Line {
        var pieces: [Piece] = []
        var width: CGFloat = 0
        var ascent: CGFloat
        var descent: CGFloat
    }

    private func lines(_ subviews: Subviews, width: CGFloat?) -> [Line] {
        let empty = Line(ascent: line.baseline, descent: line.height - line.baseline)
        var lines = [empty]
        for (index, view) in subviews.enumerated() {
            var offer = ProposedViewSize.unspecified
            var taken = view.dimensions(in: offer)
            if let width {
                // The small slack: a width that went through a layout may be a hair under the text's own.
                if !lines[lines.count - 1].pieces.isEmpty, lines[lines.count - 1].width + taken.width > width + 0.02 {
                    lines.append(empty)
                }
                if taken.width > width + 0.02 {
                    offer = ProposedViewSize(width: width, height: nil)
                    taken = view.dimensions(in: offer)
                }
            }
            let ascent = taken[VerticalAlignment.firstTextBaseline]
            var last = lines.removeLast()
            last.pieces.append(Piece(index: index, x: last.width, ascent: ascent, proposal: offer))
            last.width += taken.width
            last.ascent = max(last.ascent, ascent)
            last.descent = max(last.descent, taken.height - ascent)
            lines.append(last)
        }
        return lines
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let lines = lines(subviews, width: proposal.width)
        return CGSize(
            width: lines.map(\.width).max() ?? 0, height: lines.reduce(0) { $0 + $1.ascent + $1.descent })
    }

    /// The first line's baseline, where the item's bullet goes.
    func explicitAlignment(
        of guide: VerticalAlignment, in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews,
        cache: inout ()
    ) -> CGFloat? {
        guard guide == .firstTextBaseline else {
            return nil
        }
        return bounds.minY + (lines(subviews, width: proposal.width).first?.ascent ?? line.baseline)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var top = bounds.minY
        for line in lines(subviews, width: proposal.width) {
            // On a whole device pixel, like WebKit's baselines; a text snaps its own baseline the same way.
            let baseline = snapped(top + line.ascent)
            for piece in line.pieces {
                subviews[piece.index].place(
                    at: CGPoint(x: bounds.minX + piece.x, y: baseline - snapped(piece.ascent)), anchor: .topLeading,
                    proposal: piece.proposal)
            }
            top += line.ascent + line.descent
        }
    }

    private func snapped(_ value: CGFloat) -> CGFloat { (value * scale).rounded() / scale }
}
