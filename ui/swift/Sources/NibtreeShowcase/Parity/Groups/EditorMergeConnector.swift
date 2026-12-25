import CoreGraphics
import NibtreeUI
import SwiftUI

extension EditorNode {
    /// A MergeConnector scenario's props, read in `EditorNode`'s init. `apply`, `ignore` and `revert` stand for the
    /// handlers, as in its web adapter.
    struct MergeConnectorProps: Sendable {
        let ribbons: [NConnectorRibbon]
        let side: NConnectorSide
        let applyTitle, revertTitle: String?
        let colors: NConnectorColors
        let apply, ignore, revert: Bool

        static func ribbons(_ values: [PropValue]?) -> [NConnectorRibbon] {
            (values ?? []).map { value in
                let ribbon = value.record ?? [:]
                let number = { (name: String) in ribbon[name]?.numberValue ?? 0 }
                return NConnectorRibbon(
                    index: Int(number("index")), kind: ribbon["kind"]?.text.flatMap(NChunkKind.init) ?? .modified,
                    aTop: CGFloat(number("aTop")), aBottom: CGFloat(number("aBottom")),
                    bTop: CGFloat(number("bTop")), bBottom: CGFloat(number("bBottom")),
                    append: ribbon["append"]?.flag ?? false)
            }
        }

        @MainActor
        var view: some View {
            let nothing: (Int) -> Void = { _ in }
            return NMergeConnector(
                ribbons: ribbons, side: side, onApply: apply ? nothing : nil, onIgnore: ignore ? nothing : nil,
                onRevert: revert ? nothing : nil, applyTitle: applyTitle, revertTitle: revertTitle, colors: colors)
        }
    }
}
