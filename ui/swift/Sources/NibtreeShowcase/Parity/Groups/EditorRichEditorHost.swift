import NibtreeUI
import SwiftUI

extension EditorNode {
    /// A RichEditorHost scenario's props, read in `EditorNode`'s init. `html` is what the web adapter mounts in the
    /// element that `onready` gives it; a picture cannot show an AppKit view, so here it is the page's content.
    struct RichEditorHostProps: Sendable {
        let label, status, notice: String
        let variant: NRichEditorHostVariant
        let html: String

        @MainActor
        var view: some View {
            NRichEditorHost(label: label, status: status, notice: notice, variant: variant) {
                if !html.isEmpty {
                    NMarkdownView(source: html, label: label, render: { $0 })
                }
            }
        }
    }
}
