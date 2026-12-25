import NibtreeUI
import SwiftUI

extension EditorNode {
    /// A MarkdownEditor scenario's props, read in `EditorNode`'s init. `source` is what `getSource` returns; the other
    /// functions answer as the web adapter's do.
    struct MarkdownEditorProps: Sendable {
        let label, source: String
        let docVersion: Int
        let initialScroll: Double

        private struct NoFiles: Error {}

        @MainActor
        var view: some View {
            NMarkdownEditor(
                label: label, docVersion: docVersion, getSource: { source }, initialScroll: initialScroll,
                linkContext: {
                    NLinkContext(documentPath: "/demo/README.md", rootPath: "/demo") { $0.hasPrefix("/demo/") }
                }, loadImage: { _ in throw NoFiles() }, isDark: { false }, onedit: { _ in }, onlink: { _ in })
        }
    }
}
