import NibtreeUI
import SwiftUI

extension ListsNode {
    struct DataTableProps: Sendable {
        let columns: [NDataColumn]
        let label: String
        let rowHeight: NRowHeight
        let height: NViewHeight
        let selected: String?
        let leadWidth: Double
        let field: Bool
        /// Whether the scenario has slots for the cells; else the table shows the rows' values.
        let drawsCells: Bool

        static func drawsCells(_ node: ScenarioNode) -> Bool {
            node.slots?.keys.contains { $0 == "cell" || $0.hasPrefix("cell-") } ?? false
        }

        /// `lead` is the same for every row; an empty one means no lead column, as on the web.
        @MainActor
        func view(_ rows: [DataTableRow], lead: [ResolvedNode], empty: [ResolvedNode]) -> some View {
            let cells = Dictionary(rows.map { ($0.id, $0.cells) }) { first, _ in first }
            let drawnLead: (([String: String]) -> AnyView)? =
                lead.isEmpty ? nil : { _ in ScenarioChildren.content(lead) }
            let drawnCell: (([String: String], NDataColumn) -> AnyView)? =
                drawsCells
                ? { row, column in ScenarioChildren.content(cells[row["id"] ?? ""]?[column.id] ?? []) } : nil
            return NDataTable(
                columns: columns, rows: rows.map(\.values), rowKey: { $0["id"] ?? "" }, label: label,
                rowHeight: rowHeight, height: height, selected: .constant(selected), leadWidth: leadWidth,
                strong: { $0["strong"] == "true" }, field: field ? NListField() : nil, lead: drawnLead,
                cell: drawnCell
            ) {
                ScenarioChildren.content(empty)
            }
        }
    }

    /// A row of a DataTable: words by column id, with an `id`, and `strong: "true"` for a strong row. `cells` is what
    /// the slot `cell-<column>`, or `cell` when there is none, draws with `$value` replaced by the row's value.
    struct DataTableRow: Sendable {
        let id: String
        let values: [String: String]
        let cells: [String: [ResolvedNode]]

        init?(_ entry: PropValue, slots: [String: [ScenarioNode]]?) {
            guard let row = entry.record, let id = row["id"]?.text else {
                return nil
            }
            self.id = id
            values = row.compactMapValues(\.text)
            var cells: [String: [ResolvedNode]] = [:]
            for (column, value) in values {
                if let template = slots?["cell-\(column)"] ?? slots?["cell"] {
                    cells[column] = ResolvedNode.list(template.map { $0.replacing("$value", with: value) })
                }
            }
            self.cells = cells
        }
    }
}
