import NibtreeUI
import SwiftUI

extension EditorNode {
    /// A MergeFrame scenario's props, read in `EditorNode`'s init. `apply`, `ignore` and `revert` stand for the
    /// handlers, as in its web adapter.
    struct MergeFrameProps: Sendable {
        let label: String
        let labels: NMergeLabels
        let fileName: String
        let height: NViewHeight
        let leftRibbons, rightRibbons: [NConnectorRibbon]
        let apply, ignore, revert: Bool
        let applyTitles: NMergeSides<String>?
        let revertTitle: String?
        let actionSides: [NConnectorSide]
        let colors: NMergeSides<NConnectorColors>
        let split: NThreeSplit
        /// The panes: the node's slots of those names.
        let left, result, right: [ResolvedNode]

        static func labels(_ words: [String: String]?) -> NMergeLabels {
            NMergeLabels(
                left: words?["left"] ?? "Yours", result: words?["result"] ?? "Result",
                right: words?["right"] ?? "Theirs")
        }

        static func sides(_ values: [PropValue]?) -> [NConnectorSide] {
            guard let values else {
                return [.left, .right]
            }
            return values.compactMap { $0.text.flatMap(NConnectorSide.init(rawValue:)) }
        }

        static func colors(_ names: [String: String]?) -> NMergeSides<NConnectorColors> {
            let color = { (side: String) in
                names?[side].flatMap(NConnectorColors.init(rawValue:)) ?? NConnectorColors.kinds
            }
            return NMergeSides(left: color("left"), right: color("right"))
        }

        @MainActor
        var view: some View {
            let nothing: (Int, NConnectorSide) -> Void = { _, _ in }
            return NMergeFrame(
                label: label, labels: labels, fileName: fileName, height: height, leftRibbons: leftRibbons,
                rightRibbons: rightRibbons, onapply: apply ? nothing : nil, onignore: ignore ? nothing : nil,
                onrevert: revert ? nothing : nil, applyTitles: applyTitles, revertTitle: revertTitle,
                actionSides: actionSides, colors: colors, split: .constant(split)
            ) {
                ScenarioChildren(nodes: left)
            } result: {
                ScenarioChildren(nodes: result)
            } right: {
                ScenarioChildren(nodes: right)
            }
        }
    }
}
