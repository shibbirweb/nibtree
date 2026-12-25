import NibtreeUI
import SwiftUI

/// The web story's conflicts, with one row selected or several, and a longer table that scrolls under its header.
struct TableStory: View {
    private struct File {
        let path, kind, resolved: String
    }

    private let files = [
        File(path: "src/lib/cart.ts", kind: "Both modified", resolved: "No"),
        File(path: "src/lib/tax.ts", kind: "Deleted by them", resolved: "No"),
        File(path: "README.md", kind: "Both added", resolved: "Yes"),
    ]
    private let columns = [
        NDataColumn(id: "path", label: "Name", width: .fill),
        NDataColumn(id: "kind", label: "Yours / Theirs", width: .side, tone: .dim),
        NDataColumn(id: "resolved", label: "Resolved", width: .xsmall, tone: .dim),
    ]
    @State private var selected: String? = "src/lib/cart.ts"
    @State private var selection = ["src/lib/cart.ts"]
    @State private var opened = ""

    var body: some View {
        NStack(gap: .md) {
            NTable(
                columns: columns, rows: files, rowKey: { $0.path }, label: "Conflicts", selected: $selected,
                onOpen: { opened = $0.path }
            ) { file, column in
                NText(Self.value(file, column))
            }
            NText(opened.isEmpty ? "Double-click opens a file." : "Opened \(opened)", tone: .dim, size: .small)
            NText(
                "Multiple: Cmd-click or Shift-click selects several (\(selection.count) selected).", tone: .dim,
                size: .small)
            NTable(
                columns: columns, rows: files, rowKey: { $0.path }, label: "Conflicts, several", multiple: true,
                selection: $selection
            ) { file, column in
                NText(Self.value(file, column))
            }
            NText("More rows than fit: the header stays in view.", tone: .dim, size: .small)
            NTable(
                columns: columns, rows: Array(1...30), rowKey: { String($0) }, label: "Many files"
            ) { number, column in
                NText(column.id == "path" ? "src/file-\(number).ts" : column.id == "kind" ? "Both added" : "No")
            }
            .frame(height: 200)
        }
    }

    private static func value(_ file: File, _ column: NDataColumn) -> String {
        switch column.id {
        case "path": file.path
        case "kind": file.kind
        default: file.resolved
        }
    }
}
