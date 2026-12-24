import NibtreeUI
import SwiftUI

extension EditorNode {
    /// A PeekPanel scenario's props, read in `EditorNode`'s init.
    struct PeekPanelProps: Sendable {
        let label: String
        let title: String
        let detail: String?
        let tone: NPeekPanelTone
        let height: NPeekPanelHeight
        let actions: [ResolvedNode]
        let children: [ResolvedNode]

        @MainActor
        var view: some View {
            NPeekPanel(label: label, title: title, detail: detail, tone: tone, height: height) {
                ScenarioChildren(nodes: children)
            } actions: {
                ScenarioChildren(nodes: actions)
            }
        }
    }
}
