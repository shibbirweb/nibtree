import NibtreeUI
import SwiftUI

extension EditorNode {
    /// A MarkdownPreview scenario's props, read in `EditorNode`'s init. `source` is what `getSource` returns; the other
    /// functions answer as the web adapter's do.
    struct MarkdownPreviewProps: Sendable {
        let label, source: String
        let docVersion, initialLine: Int
        let visible, syncScroll, highlighting: Bool

        private struct NoFiles: Error {}

        @MainActor
        var view: some View {
            NMarkdownPreview(
                label: label, docVersion: docVersion, getSource: { source }, view: nil, visible: visible,
                syncScroll: syncScroll, initialLine: initialLine, highlighting: highlighting,
                loadParser: { NCodeParser.known($0) },
                linkContext: {
                    NLinkContext(documentPath: "/demo/README.md", rootPath: "/demo") { $0.hasPrefix("/demo/") }
                }, loadImage: { _ in throw NoFiles() }, isDark: { false }, onlink: { _ in }, ontoggletask: { _ in })
        }
    }
}
