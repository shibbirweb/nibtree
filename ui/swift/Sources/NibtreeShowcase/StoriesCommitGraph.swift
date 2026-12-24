import NibtreeUI
import SwiftUI

/// The web story's three rows (HEAD, a branch's commit and a merge), and a log whose rows show the graph as their
/// lead: select or hover the merge to see its ring take the row's color. The switch shows a filtered log.
struct CommitGraphStory: View {
    private struct Commit {
        let id, subject: String
        let row: NGraphRow
        let merge: Bool
    }

    private static let rows = [
        NGraphRow(lane: 0, color: 0, edges: [NGraphRow.out, 0, 0, 0, NGraphRow.out, 0, 1, 1]),
        NGraphRow(lane: 1, color: 1, edges: [NGraphRow.pass, 0, 0, 0, NGraphRow.into, 1, 1, 1, NGraphRow.out, 1, 1, 1]),
        NGraphRow(lane: 0, color: 0, edges: [NGraphRow.into, 0, 0, 0, NGraphRow.into, 1, 0, 1, NGraphRow.out, 0, 0, 0]),
    ]
    private static let log = [
        Commit(
            id: "f0a1c2d", subject: "Merge branch 'feature/cart'",
            row: NGraphRow(lane: 0, color: 0, edges: [NGraphRow.out, 0, 0, 0, NGraphRow.out, 0, 1, 1]), merge: true),
        Commit(id: "9e3779b", subject: "Add the cart total", row: rows[1], merge: false),
        Commit(
            id: "3c6ef37", subject: "Round tax to cents",
            row: NGraphRow(
                lane: 0, color: 0, edges: [NGraphRow.into, 0, 0, 0, NGraphRow.out, 0, 0, 0, NGraphRow.pass, 1, 1, 1]),
            merge: false),
        Commit(
            id: "daa66d2", subject: "First commit",
            row: NGraphRow(lane: 0, color: 0, edges: [NGraphRow.into, 0, 0, 0, NGraphRow.into, 1, 0, 1]),
            merge: false),
    ]
    private static let columns = [
        NDataColumn(id: "subject", label: "Subject", width: .fill),
        NDataColumn(id: "id", label: "Hash", width: .xsmall, tone: .faint, mono: true, small: true),
    ]

    @State private var selected: String? = CommitGraphStory.log[0].id
    @State private var filtered = false

    var body: some View {
        NStack(gap: .md) {
            NStack(gap: .none) {
                NCommitGraph(row: Self.rows[0], laneCount: 2, head: true)
                NCommitGraph(row: Self.rows[1], laneCount: 2)
                NCommitGraph(row: Self.rows[2], laneCount: 2, merge: true)
            }
            NStack(direction: .row, gap: .xs, align: .center) {
                NSwitch(checked: $filtered, label: "Only the nodes")
                NText("Only the nodes, as in a filtered log")
            }
            NDataTable(
                columns: Self.columns, rows: Self.log, rowKey: { $0.id }, label: "Commits", height: .small,
                selected: $selected, leadWidth: NCommitGraph.width(laneCount: filtered ? 1 : 2)
            ) { commit in
                NCommitGraph(
                    row: commit.row, laneCount: 2, head: commit.id == Self.log[0].id, merge: commit.merge,
                    nodeOnly: filtered)
            } cell: { commit, column in
                if column.id == "subject" {
                    NText(commit.subject, truncate: true)
                } else {
                    NText(commit.id, tone: column.tone, size: .compact, mono: true, truncate: true)
                }
            }
        }
        .frame(width: 480)
    }
}
