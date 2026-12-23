import CoreGraphics
import NibtreeTokens

/// One column's place in a data table's header or rows: its box, and the padding before its content.
struct NDataTrack: Equatable, Sendable {
    let left: CGFloat
    let width: CGFloat
    let padding: CGFloat

    /// Where its content starts, and the room it has.
    var content: CGFloat { left + padding }
    var room: CGFloat { max(0, width - padding) }
}

/// A data table's columns side by side, as DataTable.svelte's flexbox rows place them, and its plain cells' words.
enum NDataTableColumns {
    /// The columns of a row from `left` on, in `room` points: the named widths (padding included), then each `fill`
    /// column its padding and an even share of what is left (`flex: 1`), down to its padding.
    static func tracks(
        _ columns: [NDataColumnWidth], paddings: [CGFloat], from left: CGFloat, room: CGFloat
    ) -> [NDataTrack] {
        let least = zip(columns, paddings).map { column, padding in column.points ?? padding }
        let fills = columns.filter { $0 == .fill }.count
        let share = fills > 0 ? max(0, room - least.reduce(0, +)) / CGFloat(fills) : 0
        var next = left
        return columns.indices.map { index in
            let width = least[index] + (columns[index] == .fill ? share : 0)
            defer { next += width }
            return NDataTrack(left: next, width: width, padding: paddings[index])
        }
    }

    /// A row's words when the table has no `cell`: its value under each column's id, the Swift side of `cellText`
    /// (ui/web logic/table.ts). A row is a dictionary, or a struct or class whose property names are the ids; a
    /// missing or nil value is empty.
    static func texts<Row>(of row: Row, columns: [NDataColumn]) -> [String] {
        if let values = row as? [String: String] {
            return columns.map { values[$0.id] ?? "" }
        }
        var values: [String: Any] = [:]
        if let record = row as? [String: Any] {
            values = record
        } else {
            for case let (name?, value) in Mirror(reflecting: row).children {
                values[name] = value
            }
        }
        return columns.map { column in values[column.id].map(word) ?? "" }
    }

    /// A value as words; an optional's own, or none.
    private static func word(_ value: Any) -> String {
        if let text = value as? String {
            return text
        }
        let mirror = Mirror(reflecting: value)
        guard mirror.displayStyle == .optional else {
            return String(describing: value)
        }
        return mirror.children.first.map { word($0.value) } ?? ""
    }
}
