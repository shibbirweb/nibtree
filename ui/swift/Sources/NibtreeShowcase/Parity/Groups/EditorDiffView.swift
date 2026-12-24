import NibtreeUI
import SwiftUI

extension EditorNode {
    /// A DiffView scenario's props, read in `EditorNode`'s init.
    struct DiffViewProps: Sendable {
        let original, modified: String
        let layout: NDiffViewLayout
        let language: NCodeLanguage
        let height: NViewHeight
        let label: String
        let sideLabels: NDiffSideLabels?
        let ratio: Double

        @MainActor
        var view: some View {
            NDiffView(
                original: original, modified: modified, layout: layout, language: language, height: height,
                label: label, sideLabels: sideLabels, ratio: .constant(ratio))
        }
    }
}
