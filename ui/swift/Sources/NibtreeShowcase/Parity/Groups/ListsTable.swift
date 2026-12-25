import NibtreeUI
import SwiftUI

extension ListsNode {
    struct TableProps: Sendable {
        let columns: [NDataColumn]
        let label: String
        let selected: String?
        let multiple: Bool
        let selection: [String]

        /// A column of the scenario: the web's `{ id, label, width, tone, mono, small }`.
        static func column(_ entry: PropValue) -> NDataColumn? {
            guard let column = entry.record, let id = column["id"]?.text else {
                return nil
            }
            let flag = { (name: String) -> Bool in if case .bool(true)? = column[name] { true } else { false } }
            return NDataColumn(
                id: id, label: column["label"]?.text ?? "",
                width: column["width"]?.text.flatMap(NDataColumnWidth.init) ?? .fill,
                tone: column["tone"]?.text.flatMap(NText.Tone.init), mono: flag("mono"), small: flag("small"))
        }

        @MainActor
        func view(_ rows: [TableRow]) -> some View {
            NTable(
                columns: columns, rows: rows, rowKey: { $0.id }, label: label, selected: .constant(selected),
                multiple: multiple, selection: .constant(selection)
            ) { row, column in
                ScenarioChildren.content(row.cells[column.id] ?? [])
            }
        }
    }

    /// A row of a Table: its id, and what each column's cell draws by the column's id. That is the slot
    /// `cell-<column>`, or `cell` when there is none, with `$value` in its texts replaced by the row's value there.
    struct TableRow: Sendable {
        let id: String
        let cells: [String: [ResolvedNode]]

        init?(_ entry: PropValue, slots: [String: [ScenarioNode]]?) {
            guard let row = entry.record, let id = row["id"]?.text else {
                return nil
            }
            self.id = id
            var cells: [String: [ResolvedNode]] = [:]
            for (column, value) in row where column != "id" {
                let template = slots?["cell-\(column)"] ?? slots?["cell"] ?? []
                cells[column] = ResolvedNode.list(template.map { $0.replacing("$value", with: value.text ?? "") })
            }
            self.cells = cells
        }
    }
}
