import NibtreeTokens
import SwiftUI

/// Lays out tables as WebKit's automatic table layout does: every column as wide as its widest cell while they fit,
/// then narrower by their share, never thinner than their longest word.
extension NMarkdownFlow {
    @MainActor
    mutating func place(_ table: NMarkdownTable, at origin: CGPoint, width: CGFloat) -> CGFloat {
        let widths = widths(of: table, room: width)
        let whole = Self.edges(widths, table).last ?? 0
        if whole <= width + 0.01 {
            return grid(table, widths, at: origin)
        }
        // A table too wide for the page scrolls on a sheet of its own.
        let page = NMarkdownSheet(isTraced: sheet.traces != nil)
        var flow = NMarkdownFlow(sheet: page, variant: variant, turned: turned)
        let height = flow.grid(table, widths, at: .zero)
        page.size = CGSize(width: whole, height: height)
        sheet.adopt(page, at: origin)
        sheet.wides[table.id] = (CGRect(origin: origin, size: CGSize(width: width, height: height)), page)
        return height
    }

    /// Where each column's box starts, and the table's right edge at the end. A gap (or a line) is around each.
    private static func edges(_ widths: [CGFloat], _ table: NMarkdownTable) -> [CGFloat] {
        widths.reduce(into: [table.gap]) { edges, width in
            edges.append((edges.last ?? 0) + width + table.gap)
        }
    }

    /// Each column's width with its padding.
    @MainActor
    private func widths(of table: NMarkdownTable, room: CGFloat) -> [CGFloat] {
        let padding = 2 * table.paddingX
        var least = Array(repeating: padding, count: table.columns)
        var most = least
        for row in table.rows {
            for (column, cell) in row.enumerated() {
                let bounds = bounds(cell.boxes)
                least[column] = max(least[column], bounds.least + padding)
                most[column] = max(most[column], bounds.most + padding)
            }
        }
        return Self.columns(least: least, most: most, room: room - table.gap * CGFloat(table.columns + 1))
    }

    /// Shares `room` among the columns.
    static func columns(least: [CGFloat], most: [CGFloat], room: CGFloat) -> [CGFloat] {
        if most.reduce(0, +) <= room + 0.01 {
            return most
        }
        if least.reduce(0, +) >= room {
            return least
        }
        var (left, total) = (room, most.reduce(0, +))
        var widths: [CGFloat] = []
        for (small, large) in zip(least, most) {
            let width = max(small, total > 0 ? left * large / total : 0)
            widths.append(width)
            left -= width
            total -= large
        }
        // Columns held at their longest word took too much: the others give it back.
        let over = widths.reduce(0, +) - room
        let spare = zip(widths, least).reduce(0) { $0 + $1.0 - $1.1 }
        guard over > 0, spare > 0 else {
            return widths
        }
        return zip(widths, least).map { $0 - over * ($0 - $1) / spare }
    }

    /// The width boxes need at least and like best.
    @MainActor
    func bounds(_ boxes: [NMarkdownBox]) -> (least: CGFloat, most: CGFloat) {
        boxes.reduce((least: 0, most: 0)) { found, box in
            var own: (least: CGFloat, most: CGFloat) = (0, 0)
            switch box.content {
            case .boxes, .fold:
                own = bounds(box.children(turned) ?? [])
            case .lines(let lines):
                own = lines.bounds()
            case .code(let lines, _):
                own.most = lines.bounds().most
            case .table(let table):
                let widths = widths(of: table, room: .greatestFiniteMagnitude)
                own.most = Self.edges(widths, table).last ?? 0
            case .diagram(let picture):
                own.most = picture.size(room: nil).width
            case .none:
                break
            }
            let sides = box.bar + box.padding.leading + box.padding.trailing + 2 * box.side + box.indent
            return (max(found.least, own.least + sides), max(found.most, own.most + sides))
        }
    }

    @MainActor
    private mutating func grid(_ table: NMarkdownTable, _ widths: [CGFloat], at origin: CGPoint) -> CGFloat {
        let edges = Self.edges(widths, table)
        let line = table.isRuled ? table.gap : 0
        var top = origin.y + table.gap
        var rows = [origin.y]
        for (index, row) in table.rows.enumerated() {
            if let source = table.lines[index] {
                sheet.anchors.append(NMarkdownAnchor(line: source, top: top))
            }
            let heights = row.enumerated().map { column, cell in
                measure(cell.boxes, width: widths[column] - 2 * table.paddingX)
            }
            let height = (heights.max() ?? 0) + 2 * table.paddingY
            for (column, cell) in row.enumerated() {
                let left = origin.x + edges[column]
                if let fill = cell.fill {
                    let rect = CGRect(x: left, y: top, width: widths[column], height: height)
                    // A striped row is half as strong as the titles.
                    paint(rect.insetBy(dx: -line / 2, dy: -line / 2), .fill(fill, alpha: cell.isFaint ? 0.5 : 1))
                }
                // A cell's words are in the middle of its row.
                let start = CGPoint(
                    x: left + table.paddingX,
                    y: top + table.paddingY + (height - 2 * table.paddingY - heights[column]) / 2)
                _ = place(cell.boxes, at: start, width: widths[column] - 2 * table.paddingX)
            }
            top += height + table.gap
            rows.append(top - table.gap)
        }
        if table.isRuled {
            let (right, bottom) = (edges.last ?? 0, top - origin.y)
            for row in rows {
                paint(CGRect(x: origin.x, y: row, width: right, height: line), .fill(.borderStrong))
            }
            for edge in edges {
                paint(
                    CGRect(x: origin.x + edge - line, y: origin.y, width: line, height: bottom),
                    .fill(.borderStrong))
            }
        }
        return top - origin.y
    }

    /// The height of a cell's boxes, laid out on a sheet nobody sees.
    @MainActor
    private func measure(_ boxes: [NMarkdownBox], width: CGFloat) -> CGFloat {
        var flow = NMarkdownFlow(sheet: NMarkdownSheet(), variant: variant, turned: turned)
        return flow.place(boxes, at: .zero, width: width)
    }
}
