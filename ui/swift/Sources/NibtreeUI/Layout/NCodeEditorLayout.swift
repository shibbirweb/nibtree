import SwiftUI

/// A resting editor's room: the width on offer, and its set height, the height on offer or its code's. `overflow` hears
/// when the code does not fit, so the editor must scroll.
struct NCodeEditorFrame: Layout {
    let look: NCodeEditorLook
    let height: CGFloat?
    let overflow: NOptionListOverflow

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let offeredWidth = proposal.width.flatMap { $0.isFinite ? $0 : nil }
        let offeredHeight = proposal.height.flatMap { $0.isFinite ? $0 : nil }
        return MainActor.assumeIsolated {
            let width = offeredWidth ?? look.naturalWidth
            return CGSize(width: width, height: height ?? offeredHeight ?? look.contentHeight(width: width))
        }
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        MainActor.assumeIsolated {
            look.state.origin = bounds.origin
            if look.overflows(bounds.size) {
                overflow.report()
            }
        }
        for subview in subviews {
            subview.place(at: bounds.origin, anchor: .topLeading, proposal: ProposedViewSize(bounds.size))
        }
    }
}

/// The whole editor at rest, in one canvas.
struct NCodeEditorFace: View {
    let look: NCodeEditorLook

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
