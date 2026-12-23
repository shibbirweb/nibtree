import NibtreeUI
import SwiftUI

/// The web story's log of 5000 commits, with cells and a lead column the app draws, and a table of plain values that
/// loads more near its end.
struct DataTableStory: View {
    private struct Commit {
        let id, subject, author, date: String
    }

    private static let commits = (0..<5000).map { index in
        Commit(
            id: String(format: "%07x", (index * 2_654_435_761) & 0xFFF_FFFF),
            subject: index == 0 ? "Round tax to cents" : "Commit number \(5000 - index)",
            author: index % 3 == 0 ? "Alan Turing" : "Ada Lovelace", date: "\(index % 28 + 1) Oct 2026")
    }
    private static let columns = [
        NDataColumn(id: "subject", label: "Subject", width: .fill),
        NDataColumn(id: "author", label: "Author", width: .medium, tone: .dim),
        NDataColumn(id: "date", label: "Date", width: .small, tone: .dim),
        NDataColumn(id: "id", label: "Hash", width: .xsmall, tone: .faint, mono: true, small: true),
    ]

    @State private var selected: String? = DataTableStory.commits[0].id
    @State private var opened = "nothing yet"
    @State private var plain: String?
    @State private var loaded = 100
    @State private var table = NListControl()

    var body: some View {
        NStack(gap: .md) {
            NDataTable(
                columns: Self.columns, rows: Self.commits, rowKey: { $0.id }, label: "Commits", height: .medium,
                selected: $selected, leadWidth: 28, onOpen: { opened = $0.subject },
                onContextMenu: { commit, _ in opened = "a menu for \(commit.id)" }
            ) { _ in
                NStack(direction: .row, gap: .none, justify: .center) { NIcon(.commit, size: .normal) }
            } cell: { commit, column in
                if column.id == "subject", commit.id == Self.commits[0].id {
                    NRefLabel(kind: .head, label: "main")
                }
                cell(commit, column)
            }
            .control(table)
            NText("Opened: \(opened). Arrows move, Return or a double click opens.", tone: .dim, size: .small)
            NStack(direction: .row) {
                NButton("Show commit 2500") { show(2500) }
                NButton("Back to the first") { show(0) }
            }
            NText("The rows' own values; 100 more load near the end (\(loaded) now).", tone: .dim, size: .small)
            NDataTable(
                columns: Self.columns, rows: Array(Self.commits.prefix(loaded)), rowKey: { $0.id },
                label: "Commits, plain", rowHeight: .compact, height: .small, selected: $plain,
                onNearEnd: { loaded = min(Self.commits.count, loaded + 100) })
        }
    }

    private func cell(_ commit: Commit, _ column: NDataColumn) -> NText {
        switch column.id {
        case "subject":
            NText(commit.subject, weight: commit.id == Self.commits[0].id ? .semibold : nil, truncate: true)
        case "author": NText(commit.author, tone: column.tone, truncate: true)
        case "date": NText(commit.date, tone: column.tone, truncate: true)
        default: NText(commit.id, tone: column.tone, size: .compact, mono: column.mono, truncate: true)
        }
    }

    private func show(_ index: Int) {
        selected = Self.commits[index].id
        table.reveal(Self.commits[index].id, place: .center)
    }
}
