import NibtreeUI
import SwiftUI

extension EditorNode {
    /// A DiffFrame scenario's props, read in `EditorNode`'s init. `apply` and `revert` stand for the handlers, as in
    /// its web adapter.
    struct DiffFrameProps: Sendable {
        /// The panes, the find bars and the ruler's content: the node's slots of those names.
        struct Slots: Sendable {
            let original, modified, findOriginal, findModified, overview: [ResolvedNode]

            init(_ node: ScenarioNode) {
                let slot = { (name: String) in ResolvedNode.list(node.slots?[name]) }
                original = slot("original")
                modified = slot("modified")
                findOriginal = slot("findOriginal")
                findModified = slot("findModified")
                overview = slot("overview")
            }
        }

        let layout: NDiffFrameLayout
        let label: String
        let sideLabels: NDiffSideLabels?
        let ribbons: [NConnectorRibbon]?
        let applySide: NConnectorSide
        let applyTitle, revertTitle: String?
        let colors: NConnectorColors
        let ruler: Bool
        let ratio: Double
        let apply, revert: Bool
        let slots: Slots

        @MainActor @ViewBuilder
        var view: some View {
            if slots.findOriginal.isEmpty && slots.findModified.isEmpty {
                frame(findOriginal: { EmptyView() }, findModified: { EmptyView() })
            } else {
                // A slot without content draws no view at all, so its side has no find bar.
                frame {
                    if !slots.findOriginal.isEmpty {
                        ScenarioChildren(nodes: slots.findOriginal)
                    }
                } findModified: {
                    if !slots.findModified.isEmpty {
                        ScenarioChildren(nodes: slots.findModified)
                    }
                }
            }
        }

        @MainActor
        private func frame(
            @ViewBuilder findOriginal: () -> some View, @ViewBuilder findModified: () -> some View
        ) -> some View {
            let nothing: (Int) -> Void = { _ in }
            return NDiffFrame(
                layout: layout, label: label, sideLabels: sideLabels, ribbons: ribbons, applySide: applySide,
                onapply: apply ? nothing : nil, applyTitle: applyTitle, onrevert: revert ? nothing : nil,
                revertTitle: revertTitle, colors: colors, ruler: ruler, ratio: .constant(ratio)
            ) {
                ScenarioChildren(nodes: slots.original)
            } modified: {
                ScenarioChildren(nodes: slots.modified)
            } findOriginal: {
                findOriginal()
            } findModified: {
                findModified()
            } overview: {
                ScenarioChildren(nodes: slots.overview)
            }
        }
    }
}
