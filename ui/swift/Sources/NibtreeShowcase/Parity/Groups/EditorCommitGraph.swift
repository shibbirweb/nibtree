import NibtreeUI
import SwiftUI

extension EditorNode {
    /// A CommitGraph scenario's props, read in `EditorNode`'s init.
    struct CommitGraphProps: Sendable {
        let row: NGraphRow
        let laneCount: Int
        let rowHeight: NRowHeight
        let head, merge, nodeOnly: Bool

        static func row(_ value: [String: PropValue]?) -> NGraphRow {
            var edges: [Int] = []
            if case .list(let numbers) = value?["edges"] {
                edges = numbers.compactMap(\.numberValue).map { Int($0) }
            }
            return NGraphRow(
                lane: Int(value?["lane"]?.numberValue ?? 0), color: Int(value?["color"]?.numberValue ?? 0),
                edges: edges)
        }

        @MainActor
        var view: some View {
            NCommitGraph(
                row: row, laneCount: laneCount, rowHeight: rowHeight, head: head, merge: merge, nodeOnly: nodeOnly)
        }
    }
}
