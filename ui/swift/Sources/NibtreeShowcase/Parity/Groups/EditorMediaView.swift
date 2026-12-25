import NibtreeUI
import SwiftUI

extension EditorNode {
    /// A MediaView scenario's props, read in `EditorNode`'s init.
    struct MediaViewProps: Sendable {
        let kind: NMediaKind
        let src, name, info, message: String
        let zoom: Double?
        let actions: [ResolvedNode]

        @MainActor
        var view: some View {
            NMediaView(
                kind: kind, src: src, name: name, info: info, message: message, zoom: Binding.constant(zoom)
            ) {
                ScenarioChildren(nodes: actions)
            }
        }
    }
}
