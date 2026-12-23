import AppKit
import NibtreeTokens
import SwiftUI

/// A short table in a bordered box, like the conflicts dialog's files: a header row that stays in view and 28 point
/// rows that can be selected. The Swift side of ui/web `Table` (docs/components/Table.md). `cell` draws a row's cell in
/// a column; several views sit side by side. With `multiple`, Cmd or Ctrl click adds a row and Shift click a range to
/// `selection`. A double click selects and then calls `onOpen`. It fills its stack and scrolls what does not fit. It
/// draws every row: for a long list use a data table.
///
/// The box, the header and the rows' colors are one canvas under one flat layout of the cells. The table gets a scroll
/// view only once the rows do not fit (a scroll view is an AppKit view and costs many times the rows); it keeps it
/// after that, and the cells start over at that moment.
public struct NTable<Row, Cell: View>: View {
    private let columns: [NDataColumn]
    private let rows: [Row]
    private let keys: [String]
    private let label: String
    @Binding private var selected: String?
    private let multiple: Bool
    @Binding private var selection: [String]
    private let onSelect: ((Row) -> Void)?
    private let onOpen: ((Row) -> Void)?
    private let cell: (Row, NDataColumn) -> Cell
    private let look: NTableLook
    @State private var core = NTableCore()
    @State private var scrolls = false

    public init(
        columns: [NDataColumn], rows: [Row], rowKey: (Row) -> String, label: String,
        selected: Binding<String?> = .constant(nil), multiple: Bool = false,
        selection: Binding<[String]> = .constant([]), onSelect: ((Row) -> Void)? = nil,
        onOpen: ((Row) -> Void)? = nil, @ViewBuilder cell: @escaping (Row, NDataColumn) -> Cell
    ) {
        self.columns = columns
        self.rows = rows
        keys = rows.map(rowKey)
        self.label = label
        _selected = selected
        self.multiple = multiple
        _selection = selection
        self.onSelect = onSelect
        self.onOpen = onOpen
        self.cell = cell
        look = NTableLook(columns: columns, count: rows.count)
    }

    public var body: some View {
        let picked = picked
        table(picked)
            .accessibilityRepresentation { spoken(picked) }
            .layoutValue(key: NStackGrows.self, value: true)
            .layoutValue(key: NStackShrinks.self, value: true)
    }

    /// The selected rows' indices.
    private var picked: Set<Int> {
        guard multiple else {
            return Set(keys.indices.filter { keys[$0] == selected })
        }
        let ids = Set(selection)
        return Set(keys.indices.filter { ids.contains(keys[$0]) })
    }

    private func pick(_ index: Int?, clicks: Int) {
        guard let index, rows.indices.contains(index) else {
            return
        }
        let key = keys[index]
        if multiple {
            let modifiers = NSEvent.modifierFlags
            let now = NRowPick(ids: selection, anchor: core.anchor ?? selected)
            let next = now.picking(
                key, order: keys, toggle: modifiers.contains(.command) || modifiers.contains(.control),
                range: modifiers.contains(.shift))
            selection = next.ids
            core.anchor = next.anchor
        }
        selected = key
        onSelect?(rows[index])
        if clicks == 2 {
            onOpen?(rows[index])
        }
    }

    @ViewBuilder
    private func table(_ picked: Set<Int>) -> some View {
        if scrolls {
            NTableFrame(look: look) {
                NTableBorder()
                GeometryReader { room in
                    ScrollView([.horizontal, .vertical]) {
                        scrolled(picked)
                            // Never smaller than the box, so the rows stay in its top left corner.
                            .frame(
                                width: max(room.size.width, look.leastWidth),
                                height: max(room.size.height, look.height), alignment: .topLeading)
                    }
                    .scrollBounceBehavior(.basedOnSize, axes: [.horizontal, .vertical])
                    .defaultScrollAnchor(.topLeading)
                }
                .clipShape(RoundedRectangle(cornerRadius: GMRadius.control - NTableLook.border, style: .circular))
            }
        } else {
            whole(picked).clipped()
        }
    }

    /// The table while its rows fit: the box is the layout's own.
    private func whole(_ picked: Set<Int>) -> some View {
        let border = NTableLook.border
        return NTableRows(look: look, overflow: NOptionListOverflow(scrolls: $scrolls)) {
            NTableFace(look: look, core: core, rows: 0..<rows.count, selected: picked, whole: true)
            cells
        }
        .modifier(NTablePointer(core: core, row: { look.row(at: $0 - border) }, pick: pick))
    }

    /// The rows in the scroll view, the header last so that it covers what goes under it.
    private func scrolled(_ picked: Set<Int>) -> some View {
        let under = core.scrolled
        return NTableRows(look: look, overflow: nil) {
            ForEach(look.chunks, id: \.lowerBound) { chunk in
                NTableFace(look: look, core: core, rows: chunk, selected: picked, whole: false)
            }
            cells
            NTableHeader(look: look, scrolled: under)
        }
        .modifier(NTablePointer(core: core, row: { look.row(at: $0, scrolled: under.top) }, pick: pick))
    }

    private var slots: [NListSlot] {
        keys.indices.map { NListSlot(index: $0, id: keys[$0]) }
    }

    private var cells: some View {
        ForEach(slots) { slot in
            ForEach(columns.indices, id: \.self) { column in
                cell(rows[slot.index], columns[column])
                    .layoutValue(key: NTablePart.self, value: .cell(row: slot.index, column: column))
            }
        }
    }

    /// The table for VoiceOver: the header's words, then each row as one element that can be picked.
    private func spoken(_ picked: Set<Int>) -> some View {
        VStack {
            HStack {
                ForEach(columns) { column in
                    Text(column.label).accessibilityAddTraits(.isHeader)
                }
            }
            ForEach(slots) { slot in
                HStack {
                    ForEach(columns) { column in cell(rows[slot.index], column) }
                }
                .accessibilityElement(children: .combine)
                .accessibilityAddTraits(picked.contains(slot.index) ? .isSelected : [])
                .accessibilityAction { pick(slot.index, clicks: 1) }
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(label)
    }
}

/// The pointer over a table's rows: the row under it lights up, and a click picks it.
private struct NTablePointer: ViewModifier {
    let core: NTableCore
    /// The row at a height in the rows' own space.
    let row: @MainActor (CGFloat) -> Int?
    let pick: @MainActor (Int?, Int) -> Void

    func body(content: Content) -> some View {
        content
            .onContinuousHover { phase in
                switch phase {
                case .active(let spot):
                    core.hover(row(spot.y))
                case .ended:
                    core.hover(nil)
                }
            }
            .onTapGesture(coordinateSpace: .local) { spot in pick(row(spot.y), NListCore.clicks) }
    }
}
