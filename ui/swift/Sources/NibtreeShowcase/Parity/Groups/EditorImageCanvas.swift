import NibtreeUI
import SwiftUI

extension EditorNode {
    /// An ImageCanvas scenario's props, read in `EditorNode`'s init.
    struct ImageCanvasProps: Sendable {
        let src, alt: String
        let scale: Double?

        @MainActor
        var view: some View {
            NImageCanvas(src: src, alt: alt, scale: scale)
        }
    }
}
