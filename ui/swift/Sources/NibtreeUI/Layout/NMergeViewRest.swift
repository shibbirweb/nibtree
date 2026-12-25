import NibtreeTokens
import SwiftUI

/// A merge's pane at rest: its look and its colored text.
@MainActor
struct NMergePaneSheet {
    let look: NMergePaneLook
    let page: NCodePage
    let state = NDiffPaneState()

    var contentSize: CGSize {
        CGSize(
            width: look.gutter + NMergePaneLook.codeLeft + page.width + NMergePaneLook.codeRight,
            height: look.contentHeight)
    }

    func overflows(_ size: CGSize) -> Bool {
        let content = contentSize
        return content.width > size.width + 0.01 || content.height > size.height + 0.01
    }

    /// The whole pane, its background too: like the web's editors, it hides the lines the frame draws at the result's
    /// sides. SwiftUI put the canvas on whole device pixels; the words keep the fractions WebKit draws at.
    func draw(size: CGSize, palette: Palette, scale: CGFloat, in cg: CGContext) {
        let frame = state.frame
        let left = frame.minX - (frame.minX * scale).rounded() / scale
        let top = frame.minY - (frame.minY * scale).rounded() / scale
        let codeWidth = max(0, frame.width - look.gutter)
        let codeStart = left + (look.isGutterLast ? 0 : look.gutter)
        let gutterStart = look.isGutterLast ? left + codeWidth : left
        let rows = look.rows(from: -top, to: size.height - top)
        let canvas = CGRect(origin: .zero, size: size)
        cg.saveGState()
        // Code that does not fit is cut until the live pane scrolls it.
        cg.clip(to: canvas)
        cg.setFillColor(palette.cgColor(.editorBg))
        cg.fill(canvas)
        look.drawTints(
            rows, from: codeStart, to: codeStart + codeWidth, top: top, palette: palette, scale: scale, in: cg)
        for row in rows {
            let baseline = ((top + look.top(row) + look.line.baseline) * scale).rounded() / scale
            page.draw(row, x: codeStart + NMergePaneLook.codeLeft, baseline: baseline, palette: palette, in: cg)
        }
        look.drawGutter(
            rows, left: gutterStart, top: top, height: size.height, palette: palette, scale: scale, in: cg)
        for button in look.buttons where rows.contains(button.row) {
            NMergePaneLook.draw(
                button, in: look.box(button).offsetBy(dx: gutterStart, dy: top), lit: false, palette: palette,
                scale: scale, on: cg)
        }
        cg.restoreGState()
    }
}

/// A resting pane's room: all that is on offer. `overflow` hears when the text does not fit, so the panes must scroll.
struct NMergePaneRoom: Layout {
    let sheet: NMergePaneSheet
    let overflow: NOptionListOverflow

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width.flatMap { $0.isFinite ? $0 : nil }
        let height = proposal.height.flatMap { $0.isFinite ? $0 : nil }
        return MainActor.assumeIsolated {
            let content = sheet.contentSize
            return CGSize(width: width ?? content.width, height: height ?? content.height)
        }
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        MainActor.assumeIsolated {
            sheet.state.frame = bounds
            // No room at all is a frame that is not laid out yet.
            if bounds.width > 0, bounds.height > 0, sheet.overflows(bounds.size) {
                overflow.report()
            }
        }
        for subview in subviews {
            subview.place(at: bounds.origin, anchor: .topLeading, proposal: ProposedViewSize(bounds.size))
        }
    }
}

/// The whole pane at rest, in one canvas.
struct NMergePaneFace: View {
    let sheet: NMergePaneSheet

    var body: some View {
        let sheet = sheet
        Canvas(opaque: false, rendersAsynchronously: false) { context, size in
            MainActor.assumeIsolated {
                let palette = context.environment.nibtreePalette
                let scale = max(1, context.environment.displayScale)
                context.withCGContext { cg in
                    sheet.draw(size: size, palette: palette, scale: scale, in: cg)
                }
            }
        }
    }
}
