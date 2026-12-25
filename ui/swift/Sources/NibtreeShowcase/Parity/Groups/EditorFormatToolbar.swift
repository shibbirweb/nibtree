import NibtreeTokens
import NibtreeUI
import SwiftUI

extension EditorNode {
    /// A FormatToolbar scenario's props, read in `EditorNode`'s init.
    struct FormatToolbarProps: Sendable {
        let items: [NFormatTool?]
        let label: String

        /// The web's items: a null is a divider.
        static func tools(_ values: [PropValue]?) -> [NFormatTool?] {
            (values ?? []).map { value in
                guard let tool = value.record else {
                    return nil
                }
                return NFormatTool(
                    id: tool["id"]?.text ?? "", icon: tool["icon"]?.text.flatMap(GMIconName.init(rawValue:)) ?? .file,
                    label: tool["label"]?.text ?? "", disabled: tool["disabled"]?.flag ?? false,
                    menu: tool["menu"]?.flag ?? false)
            }
        }

        @MainActor
        var view: some View {
            NFormatToolbar(items: items, label: label) { _, _ in }
        }
    }
}
