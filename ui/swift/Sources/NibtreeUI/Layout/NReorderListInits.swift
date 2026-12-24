import SwiftUI

extension NReorderList where Heading == EmptyView, Detail == EmptyView {
    /// Rows with nothing above or under them.
    public init(
        items: [Item], itemKey: (Item) -> String, label: String, onReorder: @escaping (Int, Int) -> Void,
        rowLabel: ((Item) -> String)? = nil, canDrop: ((Int, Int) -> Bool)? = nil, dragBy: NReorderDragBy = .grip,
        maxHeight: NListBoxMaxHeight = .none, onKey: ((KeyPress, Int) -> KeyPress.Result)? = nil,
        @ViewBuilder row: @escaping (Item, Int) -> Row
    ) {
        self.init(
            items: items, itemKey: itemKey, label: label, onReorder: onReorder, rowLabel: rowLabel, canDrop: canDrop,
            dragBy: dragBy, maxHeight: maxHeight, onKey: onKey, row: row, heading: { _, _ in EmptyView() },
            detail: { _, _ in EmptyView() })
    }
}
