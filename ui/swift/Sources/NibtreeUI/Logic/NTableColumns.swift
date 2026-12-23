import Foundation
import NibtreeTokens

/// A table column's width: a named one from the table column tokens, or `fill` for the rest of the row.
public enum NDataColumnWidth: String, CaseIterable, Sendable {
    case fill, xsmall, small, side, medium, large

    /// Points: xsmall 82, small 110, side 130, medium 150, large 220; nil for the rest of the row.
    public var points: CGFloat? {
        switch self {
        case .fill: nil
        case .xsmall: GMTableColumn.xsmall
        case .small: GMTableColumn.small
        case .side: GMTableColumn.side
        case .medium: GMTableColumn.medium
        case .large: GMTableColumn.large
        }
    }
}

/// A table's column: its header label, its width, and how a data table's plain cells read (`tone`, `mono`, `small`):
/// the Swift side of ui/web's `DataColumn` (logic/table.ts).
public struct NDataColumn: Identifiable, Equatable, Sendable {
    public let id: String
    public let label: String
    public let width: NDataColumnWidth
    public let tone: NText.Tone?
    public let mono: Bool
    public let small: Bool

    public init(
        id: String, label: String, width: NDataColumnWidth, tone: NText.Tone? = nil, mono: Bool = false,
        small: Bool = false
    ) {
        self.id = id
        self.label = label
        self.width = width
        self.tone = tone
        self.mono = mono
        self.small = small
    }
}

/// Widths in a table's rows, as CSS grid and flexbox work them out.
enum NTableColumns {
    /// Each column's width in a row with `room` between its paddings: the named ones, then an even share of what is
    /// left for each `fill` (`minmax(0, 1fr)`), down to nothing.
    static func widths(_ columns: [NDataColumnWidth], room: CGFloat, gap: CGFloat) -> [CGFloat] {
        let fills = columns.filter { $0 == .fill }.count
        let share = fills > 0 ? max(0, room - least(columns, gap: gap)) / CGFloat(fills) : 0
        return columns.map { $0.points ?? share }
    }

    /// The least room the columns take: the named widths and the gaps.
    static func least(_ columns: [NDataColumnWidth], gap: CGFloat) -> CGFloat {
        columns.reduce(0) { $0 + ($1.points ?? 0) } + CGFloat(max(0, columns.count - 1)) * gap
    }

    /// The sizes of a cell's views in `room` points, the gaps between them taken off: their own, growing ones sharing
    /// what is left. Views too wide together shrink in proportion (`flex-shrink: 1`); one that cannot get as narrow
    /// as its part keeps its width, and the others give more. `measure` sizes a view for an offered width.
    static func fit(
        _ natural: [CGSize], grows: [Bool], room: CGFloat, measure: (Int, CGFloat) -> CGSize
    ) -> [CGSize] {
        var sizes = natural
        for index in sizes.indices where grows[index] {
            sizes[index].width = 0
        }
        var open = sizes.indices.filter { !grows[$0] }
        while !open.isEmpty {
            let used = sizes.reduce(0) { $0 + $1.width }
            guard used > room + 0.01 else {
                break
            }
            let wanted = open.reduce(0) { $0 + natural[$1].width }
            let ratio = wanted > 0 ? max(0, room - (used - wanted)) / wanted : 0
            var stuck: [Int] = []
            var shrunk = sizes
            for index in open {
                let part = natural[index].width * ratio
                let size = measure(index, part)
                if size.width > part + 0.01 {
                    stuck.append(index)
                    sizes[index] = size
                } else {
                    shrunk[index] = CGSize(width: part, height: size.height)
                }
            }
            if stuck.isEmpty {
                sizes = shrunk
                break
            }
            open.removeAll { stuck.contains($0) }
        }
        let growing = sizes.indices.filter { grows[$0] }
        let share = max(0, room - sizes.reduce(0) { $0 + $1.width }) / CGFloat(max(1, growing.count))
        for index in growing {
            sizes[index] = CGSize(width: share, height: measure(index, share).height)
        }
        return sizes
    }
}
