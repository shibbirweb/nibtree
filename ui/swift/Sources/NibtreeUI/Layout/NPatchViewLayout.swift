import NibtreeTokens
import SwiftUI

/// The patch view's room: the face and, over it, the pages. `overflow` hears when the rows do not fit; nil once they
/// scroll.
struct NPatchViewFrame: Layout {
    let look: NPatchViewLook
    let overflow: NOptionListOverflow?

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        look.boxSize(
            width: proposal.width.flatMap { $0.isFinite ? $0 : nil },
            height: proposal.height.flatMap { $0.isFinite ? $0 : nil })
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        look.state.origin = bounds.origin
        if let overflow, look.overflows(bounds.size) {
            overflow.report()
        }
        for subview in subviews {
            subview.place(at: bounds.origin, anchor: .topLeading, proposal: ProposedViewSize(bounds.size))
        }
    }
}

/// The box, and the rows while no pages show them, in one canvas.
struct NPatchViewFace: View {
    let look: NPatchViewLook
    let words: Bool

    var body: some View {
        let (look, words) = (look, words)
        Canvas(opaque: false, rendersAsynchronously: false) { context, size in
            MainActor.assumeIsolated {
                let palette = context.environment.nibtreePalette
                let scale = max(1, context.environment.displayScale)
                context.withCGContext { cg in
                    cg.setFillColor(palette.cgColor(.editorBg))
                    cg.fill(CGRect(origin: .zero, size: size))
                    if words {
                        // SwiftUI put the canvas on whole device pixels; the rows keep the fractions WebKit draws at.
                        let origin = look.state.origin
                        let left = origin.x - (origin.x * scale).rounded() / scale
                        let top = origin.y - (origin.y * scale).rounded() / scale + GMPatchViewTokens.paddingY
                        look.draw(
                            0..<look.rows.count, width: size.width, left: left, top: top, words: true,
                            palette: palette, scale: scale, in: cg)
                    }
                }
            }
        }
    }
}

/// The rows in chunks, only the ones in sight: drawn, or selectable once `live`. In a scroll view once `scrolls`.
struct NPatchViewPages: View {
    let look: NPatchViewLook
    let live: Bool
    let scrolls: Bool

    var body: some View {
        GeometryReader { room in
            if scrolls {
                ScrollView([.horizontal, .vertical]) {
                    // Never smaller than the box, so a short patch stays in the top left corner.
                    chunks(width: room.size.width)
                        .frame(minWidth: room.size.width, minHeight: room.size.height, alignment: .topLeading)
                }
                .scrollBounceBehavior(.basedOnSize, axes: [.horizontal, .vertical])
                .defaultScrollAnchor(.topLeading)
            } else {
                chunks(width: room.size.width)
            }
        }
    }

    private func chunks(width: CGFloat) -> some View {
        LazyVStack(alignment: .leading, spacing: 0) {
            ForEach(look.chunks, id: \.lowerBound) { rows in
                NPatchViewChunk(look: look, rows: rows, width: width, live: live)
            }
        }
        .padding(.vertical, GMPatchViewTokens.paddingY)
    }
}

/// Some of the rows, their tints as wide as the box (`width`) or as their own text when that is wider.
private struct NPatchViewChunk: View {
    let look: NPatchViewLook
    let rows: Range<Int>
    let width: CGFloat
    let live: Bool

    var body: some View {
        let (look, rows, width, live) = (look, rows, width, live)
        ZStack(alignment: .topLeading) {
            Canvas(opaque: false, rendersAsynchronously: false) { context, _ in
                MainActor.assumeIsolated {
                    let palette = context.environment.nibtreePalette
                    let scale = max(1, context.environment.displayScale)
                    context.withCGContext { cg in
                        look.draw(rows, width: width, top: 0, words: !live, palette: palette, scale: scale, in: cg)
                    }
                }
            }
            if live {
                NPatchViewText(look: look, rows: rows)
                    .offset(x: GMPatchViewTokens.linePaddingX)
            }
        }
        .frame(width: max(width, look.width), height: look.height(rows), alignment: .topLeading)
    }
}

/// A chunk's rows as SwiftUI's own text, moved onto WebKit's line boxes like a selectable `NText`.
private struct NPatchViewText: View {
    let look: NPatchViewLook
    let rows: Range<Int>
    @Environment(\.nibtreePalette) private var palette

    var body: some View {
        let line = look.line
        Text(look.text(rows, palette: palette))
            .font(NTypography.font(look.font))
            .lineSpacing(max(0, line.between))
            .fixedSize()
            .padding(EdgeInsets(top: line.top, leading: 0, bottom: line.bottom, trailing: 0))
            .textSelection(.enabled)
    }
}
