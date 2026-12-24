import NibtreeUI
import SwiftUI

extension EditorNode {
    /// A CodeEditor scenario's props, read in `EditorNode`'s init.
    struct CodeEditorProps: Sendable {
        let value: String
        let language: NCodeLanguage
        let readOnly, lineNumbers, wrap: Bool
        let height: NViewHeight
        let label: String

        @MainActor
        var view: some View {
            NCodeEditor(
                value: .constant(value), language: language, readOnly: readOnly, lineNumbers: lineNumbers, wrap: wrap,
                height: height, label: label)
        }
    }
}
