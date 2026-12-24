import SwiftUI

/// A resting pane's room: all that is on offer. `overflow` hears when the text does not fit, so the pane must scroll.
struct NDiffPaneRoom: Layout {
    let look: NDiffPaneLook
    let overflow: NOptionListOverflow

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width.flatMap { $0.isFinite ? $0 : nil }
        let height = proposal.height.flatMap { $0.isFinite ? $0 : nil }
        return MainActor.assumeIsolated {
            let content = look.contentSize
            return CGSize(width: width ?? content.width, height: height ?? content.height)
        }
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        MainActor.assumeIsolated {
            look.state.frame = bounds
            // No room at all is a frame that is not laid out yet, or a side dragged shut.
            if bounds.width > 0, bounds.height > 0, look.overflows(bounds.size) {
                overflow.report()
            }
        }
        for subview in subviews {
            subview.place(at: bounds.origin, anchor: .topLeading, proposal: ProposedViewSize(bounds.size))
        }
    }
}

/// The whole pane at rest, in one canvas.
struct NDiffPaneFace: View {
    let look: NDiffPaneLook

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
    }
}
