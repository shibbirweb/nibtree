import NibtreeUI
import SwiftUI

extension LayoutNode {
    /// A PaneRow scenario's props, read in `LayoutNode`'s `case "PaneRow":` (kept here, as that file is near the line
    /// limit).
    struct PaneRowProps: Sendable {
        /// A pane with its content: the node's slot named after its key.
        struct Pane: NPaneShare, Sendable {
            let key: String
            let share: Double
            let content: [ResolvedNode]
        }

        let panes: [Pane]
        let focused: String?
        let resizeLabel: String
        /// JSON holds no functions: `resizable` stands for an `onresize`, which puts handles between the panes.
        let resizable: Bool

        static func panes(_ node: ScenarioNode) -> [Pane] {
            (node.list("panes") ?? []).compactMap { entry in
                guard let pane = entry.record, let key = pane["key"]?.text else {
                    return nil
                }
                return Pane(
                    key: key, share: pane["share"]?.numberValue ?? 0, content: ResolvedNode.list(node.slots?[key]))
            }
        }

        @MainActor
        var view: some View {
            NPaneRow(
                panes: panes, focused: focused, resizeLabel: resizeLabel,
                onresize: resizable ? { _, _, _ in } : nil
            ) { pane, _ in
                ScenarioChildren(nodes: pane.content)
            }
        }
    }
}
