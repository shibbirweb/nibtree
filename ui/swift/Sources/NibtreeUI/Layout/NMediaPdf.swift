import PDFKit
import SwiftUI

/// A PDF in the system's viewer, on the editor's background. `src` is a `data:` or a `file:` URL; one that cannot be
/// read leaves the view empty.
struct NMediaPdf: NSViewRepresentable {
    let src: String
    let name: String

    /// The file the viewer shows, so an update for another reason does not open it again.
    final class Coordinator {
        var src: String?
    }

    func makeCoordinator() -> Coordinator {
        Coordinator()
    }

    func makeNSView(context: Context) -> PDFView {
        let view = PDFView(frame: .zero)
        view.displayMode = .singlePageContinuous
        view.autoScales = true
        return view
    }

    func updateNSView(_ view: PDFView, context: Context) {
        let fill = context.environment.nibtreePalette.cgColor(.editorBg)
        view.backgroundColor = NSColor(cgColor: fill) ?? .textBackgroundColor
        view.setAccessibilityLabel(name)
        guard context.coordinator.src != src else {
            return
        }
        context.coordinator.src = src
        view.document = NCanvasImage.data(src).flatMap { PDFDocument(data: $0) }
    }

    /// As wide and high as offered: a page's own size must not push the view past its room.
    func sizeThatFits(_ proposal: ProposedViewSize, nsView: PDFView, context: Context) -> CGSize? {
        proposal.replacingUnspecifiedDimensions(by: .zero)
    }

    /// Memory is a feature: the document goes at once, not with the view (the web's `releaseMedia`).
    static func dismantleNSView(_ view: PDFView, coordinator: Coordinator) {
        view.document = nil
    }
}
