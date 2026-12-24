import NibtreeUI
import SwiftUI

extension EditorNode {
    /// A MarkdownView scenario's props, read in `EditorNode`'s init.
    struct MarkdownViewProps: Sendable {
        let source: String
        let label: String
        let variant: NMarkdownView.Variant

        @MainActor
        var view: some View {
            NMarkdownView(source: source, label: label, variant: variant)
        }
    }
}
