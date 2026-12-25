import NibtreeTokens
import SwiftUI

/// A table of many rows with a header, like the log: columns with named widths (or the rest of the row), an optional
/// lead column such as the commit graph, and an `NList` under the header that owns the keys, the selection and the
/// scrolling. The Swift side of ui/web `DataTable` (docs/components/DataTable.md). Only the rows around those in view
/// are drawn.
///
/// Without `cell` a row shows its value under each column's id (a dictionary's, or the property of that name), in the
/// column's `tone`, `mono` and `small`; those words and the row's color are one canvas. The views of `cell` have their
/// own style: give an `NText` its tone, and `truncate` for an ellipsis. A `strong` row's first column is bold when it
/// fills the row after a lead, as on the web; with `cell`, set the text's weight.
///
/// Where the web passes DOM objects: `field` is an `NListField`, `focus()` and `reveal()` are on an `NListControl`
/// (`control(_:)`), and `onContextMenu` gets the spot in the window, from its top left.
public struct NDataTable<Row, Lead: View, Cell: View, Empty: View>: View {
    private let look: NDataTableLook
    private let rows: [Row]
    private let rowKey: (Row) -> String
    private let label: String
    private let rowHeight: NRowHeight
    private let height: NViewHeight
    private let selected: Binding<String?>
    private let strong: (Row) -> Bool
    private let field: NListField?
    private let onOpen: ((Row) -> Void)?
    private let onContextMenu: ((Row, CGPoint) -> Void)?
    private let onNearEnd: (() -> Void)?
    private let lead: ((Row) -> Lead)?
    private let cell: ((Row, NDataColumn) -> Cell)?
    private let empty: Empty
    private var controller: NListControl?

    /// Every part: a nil `lead` or `cell` leaves the lead column out or shows the rows' values.
    public init(
        columns: [NDataColumn], rows: [Row], rowKey: @escaping (Row) -> String, label: String,
        rowHeight: NRowHeight = .relaxed, height: NViewHeight = .fill, selected: Binding<String?> = .constant(nil),
        leadWidth: CGFloat = 0, strong: @escaping (Row) -> Bool = { _ in false }, field: NListField? = nil,
        onOpen: ((Row) -> Void)? = nil, onContextMenu: ((Row, CGPoint) -> Void)? = nil,
        onNearEnd: (() -> Void)? = nil, lead: ((Row) -> Lead)?, cell: ((Row, NDataColumn) -> Cell)?,
        @ViewBuilder empty: () -> Empty
    ) {
        look = NDataTableLook(
            columns: columns, rowHeight: rowHeight.points, leadWidth: leadWidth, leads: lead != nil)
        self.rows = rows
        self.rowKey = rowKey
        self.label = label
        self.rowHeight = rowHeight
        self.height = height
        self.selected = selected
        self.strong = strong
        self.field = field
        self.onOpen = onOpen
        self.onContextMenu = onContextMenu
        self.onNearEnd = onNearEnd
        self.lead = lead
        self.cell = cell
        self.empty = empty()
    }

    /// The table with its `focus()` and `reveal()` in `control`.
    public func control(_ control: NListControl) -> Self {
        var table = self
        table.controller = control
        return table
    }

    public var body: some View {
        let placed = NTablePlaced()
        NDataTableFrame(look: look, fills: height.points == nil, placed: placed) {
            NDataTableHeader(look: look, placed: placed)
            list
        }
        .layoutValue(key: NStackGrows.self, value: true)
        .layoutValue(key: NStackShrinks.self, value: true)
    }

    private var list: some View {
        let menu: ((Row, CGPoint, Bool) -> Void)? = onContextMenu.map { open in
            { row, spot, _ in open(row, spot) }
        }
        let shown = NList(
            items: rows, itemKey: rowKey, label: label, selected: selected, height: height, virtual: rowHeight,
            field: field, onActivate: onOpen, onContextMenu: menu, onNearEnd: onNearEnd
        ) { row, state in
            drawn(row, selected: state.selected)
        } empty: {
            empty
        }
        let table = controller.map { shown.control($0) } ?? shown
        guard cell == nil, lead == nil else {
            return table
        }
        // Rows of only words are one canvas.
        let (look, rows) = (look, rows)
        return table.drawing { range, isSelected in
            AnyView(
                NDataTableRun(
                    look: look, texts: range.map { NDataTableColumns.texts(of: rows[$0], columns: look.columns) },
                    selected: Set(range.indices.filter { isSelected($0) }.map { $0 - range.lowerBound })))
        }
    }

    private func drawn(_ row: Row, selected: Bool) -> some View {
        NDataTableRow(
            look: look, texts: cell == nil ? NDataTableColumns.texts(of: row, columns: look.columns) : [],
            strong: strong(row), selected: selected
        ) {
            if let lead {
                // As big as the row's layout offers: the lead's width and the row's height.
                let box = NStackLayout(
                    axis: .vertical, spacing: 0, align: .stretch, justify: .start, fills: true, boxed: true)
                box { lead(row) }
                    .clipped()
                    .layoutValue(key: NDataPart.self, value: .lead)
            }
        } cells: {
            if let cell {
                ForEach(look.columns.indices, id: \.self) { index in
                    let column = look.columns[index]
                    NDataCellLayout(
                        padding: look.isStrong(index) ? GMSpace.s2 : GMDataTableTokens.cellPaddingLeft,
                        fill: column.width == .fill, line: look.cells[index].line
                    ) {
                        cell(row, column)
                    }
                    .clipped()
                    .environment(\.nibtreeCurrentColor, look.cells[index].tone)
                    .layoutValue(key: NDataPart.self, value: .cell(index))
                }
            }
        }
    }
}

extension NDataTable where Lead == EmptyView, Cell == EmptyView, Empty == EmptyView {
    /// A table of the rows' own values.
    public init(
        columns: [NDataColumn], rows: [Row], rowKey: @escaping (Row) -> String, label: String,
        rowHeight: NRowHeight = .relaxed, height: NViewHeight = .fill, selected: Binding<String?> = .constant(nil),
        field: NListField? = nil, onOpen: ((Row) -> Void)? = nil, onContextMenu: ((Row, CGPoint) -> Void)? = nil,
        onNearEnd: (() -> Void)? = nil
    ) {
        self.init(
            columns: columns, rows: rows, rowKey: rowKey, label: label, rowHeight: rowHeight, height: height,
            selected: selected, field: field, onOpen: onOpen, onContextMenu: onContextMenu, onNearEnd: onNearEnd,
            lead: nil, cell: nil
        ) { EmptyView() }
    }
}

extension NDataTable where Lead == EmptyView, Empty == EmptyView {
    /// A table that draws its cells.
    public init(
        columns: [NDataColumn], rows: [Row], rowKey: @escaping (Row) -> String, label: String,
        rowHeight: NRowHeight = .relaxed, height: NViewHeight = .fill, selected: Binding<String?> = .constant(nil),
        field: NListField? = nil, onOpen: ((Row) -> Void)? = nil, onContextMenu: ((Row, CGPoint) -> Void)? = nil,
        onNearEnd: (() -> Void)? = nil, @ViewBuilder cell: @escaping (Row, NDataColumn) -> Cell
    ) {
        self.init(
            columns: columns, rows: rows, rowKey: rowKey, label: label, rowHeight: rowHeight, height: height,
            selected: selected, field: field, onOpen: onOpen, onContextMenu: onContextMenu, onNearEnd: onNearEnd,
            lead: nil, cell: cell
        ) { EmptyView() }
    }
}

extension NDataTable where Empty == EmptyView {
    /// A table that draws its cells after a lead column, such as the commit graph.
    public init(
        columns: [NDataColumn], rows: [Row], rowKey: @escaping (Row) -> String, label: String,
        rowHeight: NRowHeight = .relaxed, height: NViewHeight = .fill, selected: Binding<String?> = .constant(nil),
        leadWidth: CGFloat, strong: @escaping (Row) -> Bool = { _ in false }, field: NListField? = nil,
        onOpen: ((Row) -> Void)? = nil, onContextMenu: ((Row, CGPoint) -> Void)? = nil,
        onNearEnd: (() -> Void)? = nil, @ViewBuilder lead: @escaping (Row) -> Lead,
        @ViewBuilder cell: @escaping (Row, NDataColumn) -> Cell
    ) {
        self.init(
            columns: columns, rows: rows, rowKey: rowKey, label: label, rowHeight: rowHeight, height: height,
            selected: selected, leadWidth: leadWidth, strong: strong, field: field, onOpen: onOpen,
            onContextMenu: onContextMenu, onNearEnd: onNearEnd, lead: lead, cell: cell
        ) { EmptyView() }
    }
}
