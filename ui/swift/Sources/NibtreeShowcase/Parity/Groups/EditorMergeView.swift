import NibtreeUI
import SwiftUI

extension EditorNode {
    /// A MergeView scenario's props, read in `EditorNode`'s init. `apply` and `ignore` stand for the handlers, as in
    /// its web adapter.
    struct MergeViewProps: Sendable {
        let left, result, right: String
        let chunks: [NMergeChunk]
        let labels: NMergeLabels
        let fileName: String
        let language: NCodeLanguage
        let height: NViewHeight
        let label: String
        let apply, ignore: Bool

        static func chunks(_ values: [PropValue]?) -> [NMergeChunk] {
            (values ?? []).map { value in
                let chunk = value.record ?? [:]
                return NMergeChunk(
                    kind: chunk["kind"]?.text.flatMap(NChunkKind.init(rawValue:)) ?? .modified,
                    left: lines(chunk["left"]), result: lines(chunk["result"]), right: lines(chunk["right"]))
            }
        }

        /// The web's [start, end] pair.
        private static func lines(_ value: PropValue?) -> Range<Int> {
            guard case .list(let ends) = value, ends.count == 2, let start = ends[0].numberValue,
                let end = ends[1].numberValue
            else {
                return 0..<0
            }
            return Int(start)..<Int(max(start, end))
        }

        @MainActor
        var view: some View {
            let nothing: (Int, NConnectorSide) -> Void = { _, _ in }
            return NMergeView(
                left: left, result: .constant(result), right: right, chunks: chunks, labels: labels,
                fileName: fileName, language: language, height: height, label: label,
                onapply: apply ? nothing : nil, onignore: ignore ? nothing : nil)
        }
    }
}
