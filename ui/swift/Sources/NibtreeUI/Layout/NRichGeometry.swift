import CoreText
import SwiftUI

/// Where the places of a rich document are on its sheet: the caret for a place, and the place for a point.
@MainActor
final class NRichGeometry {
    /// One row of one block's words, or a block without any.
    private struct Row {
        let block: Int
        /// Its words' box on the page, before a wide block is scrolled.
        let rect: CGRect
        var trace: NMarkdownTrace?
        var number = 0
        /// The block that scrolls it, and where that one's sheet starts.
        var wide: Int?
        var start = CGPoint.zero

        var row: NMarkdownLines.Row? { trace?.rows[number] }
    }

    let sheet: NMarkdownSheet
    /// How far each wide block is scrolled.
    var shifts: [Int: CGFloat] = [:]
    private let lengths: [Int]
    private var rows: [Row] = []
    /// The rows of each block.
    private var places: [Int: Range<Int>] = [:]

    init(sheet: NMarkdownSheet, document: NRichDocument, blocks: [ObjectIdentifier: Int]) {
        self.sheet = sheet
        lengths = document.blocks.map(\.text.length)
        add(sheet, at: .zero, wide: nil, blocks)
        for (id, wide) in sheet.wides {
            add(wide.sheet, at: wide.rect.origin, wide: id, blocks)
        }
        for (block, rect) in sheet.atoms where block < lengths.count {
            rows.append(Row(block: block, rect: rect))
        }
        rows.sort { ($0.block, $0.number) < ($1.block, $1.number) }
        for (index, row) in rows.enumerated() {
            places[row.block] = (places[row.block]?.lowerBound ?? index)..<(index + 1)
        }
    }

    private func add(_ sheet: NMarkdownSheet, at start: CGPoint, wide: Int?, _ blocks: [ObjectIdentifier: Int]) {
        for trace in sheet.traces ?? [] {
            guard let block = blocks[ObjectIdentifier(trace.lines)] else {
                continue
            }
            var top = trace.origin.y + start.y
            for (number, row) in trace.rows.enumerated() {
                let left = trace.origin.x + start.x + trace.lines.shift(row, room: trace.room)
                let rect = CGRect(x: left, y: top, width: row.width, height: row.height)
                rows.append(Row(block: block, rect: rect, trace: trace, number: number, wide: wide, start: start))
                top += row.height
            }
        }
    }

    // MARK: Places to points

    private func row(of spot: NRichSpot) -> Int? {
        places[spot.block].flatMap { range in
            range.last { (rows[$0].row?.range.lowerBound ?? 0) <= spot.offset } ?? range.first
        }
    }

    private func shift(_ row: Row) -> CGFloat { row.wide.flatMap { shifts[$0] } ?? 0 }

    /// The caret's line at `spot`, or the whole box of a block without words.
    func caret(_ spot: NRichSpot) -> CGRect? {
        guard let index = row(of: spot) else {
            return nil
        }
        let place = rows[index]
        guard let trace = place.trace, let row = place.row else {
            return place.rect
        }
        let end = min(max(spot.offset, row.range.lowerBound), trace.lines.text.length)
        let width = trace.lines.width(row.range.lowerBound..<end, room: trace.room)
        let metrics = NMarkdownMetrics.of(trace.lines.strut)
        return CGRect(
            x: place.rect.minX - shift(place) + width, y: place.rect.minY + row.baseline - metrics.ascent, width: 0,
            height: metrics.ascent + metrics.descent)
    }

    /// The boxes of a stretch of one block's words, one for each row.
    func boxes(_ block: Int, _ range: Range<Int>) -> [CGRect] {
        (places[block] ?? 0..<0).compactMap { index in
            let place = rows[index]
            guard let trace = place.trace, let row = place.row, row.range.overlaps(range) else {
                return nil
            }
            let part = row.range.clamped(to: range)
            let left = trace.lines.width(row.range.lowerBound..<part.lowerBound, room: trace.room)
            return CGRect(
                x: place.rect.minX - shift(place) + left, y: place.rect.minY,
                width: trace.lines.width(part, room: trace.room), height: place.rect.height)
        }
    }

    /// The box of a block without words.
    func atom(_ block: Int) -> CGRect? { sheet.atoms[block] }

    // MARK: Points to places

    func spot(at point: CGPoint) -> NRichSpot? {
        spot(at: point, among: Array(rows.indices))
    }

    private func spot(at point: CGPoint, among indices: [Int]) -> NRichSpot? {
        func away(_ index: Int) -> (CGFloat, CGFloat) {
            let rect = rows[index].rect
            let left = rect.minX - shift(rows[index])
            return (
                max(rect.minY - point.y, point.y - rect.maxY, 0), max(left - point.x, point.x - left - rect.width, 0)
            )
        }
        return indices.min { away($0) < away($1) }.map { spot(rows[$0], x: point.x) }
    }

    private func spot(_ place: Row, x: CGFloat) -> NRichSpot {
        guard let trace = place.trace, let row = place.row else {
            return NRichSpot(block: place.block, offset: 0)
        }
        let offset = trace.lines.offset(at: x - place.rect.minX + shift(place), in: row, room: trace.room)
        return NRichSpot(block: place.block, offset: min(offset, lengths[place.block]))
    }

    /// The place one row up or down at `x`; nil past the first and the last.
    func spot(from spot: NRichSpot, x: CGFloat, down: Bool) -> NRichSpot? {
        guard let index = row(of: spot) else {
            return nil
        }
        let own = rows[index].rect
        func gap(_ other: Int) -> CGFloat {
            down ? rows[other].rect.minY - own.maxY : own.minY - rows[other].rect.maxY
        }
        let others = rows.indices.filter { $0 != index && gap($0) > -1 }
        guard let nearest = others.map(gap).min() else {
            return nil
        }
        let line = others.filter { gap($0) < nearest + 1 }
        let point = CGPoint(x: x, y: down ? own.maxY + nearest + 1 : own.minY - nearest - 1)
        return self.spot(at: point, among: line)
    }

    /// The first and the last place of the row `spot` is on.
    func ends(_ spot: NRichSpot) -> (first: NRichSpot, last: NRichSpot) {
        guard let index = row(of: spot), let trace = rows[index].trace, let row = rows[index].row else {
            return (spot, spot)
        }
        let length = lengths[spot.block]
        var end = length
        if index + 1 < rows.count, rows[index + 1].block == spot.block, let next = rows[index + 1].row {
            end = max(row.range.lowerBound, next.range.lowerBound - 1)
            if trace.lines.text.character(at: end) != .newline {
                end = row.range.upperBound
            }
        }
        return (
            NRichSpot(block: spot.block, offset: min(row.range.lowerBound, length)),
            NRichSpot(block: spot.block, offset: min(end, length))
        )
    }

    // MARK: Drawing

    /// What the page draws as selected.
    func marks(_ selection: NRichSelection) -> NMarkdownMarks {
        var marks = NMarkdownMarks()
        marks.shifts = shifts
        if selection.isEmpty {
            return marks
        }
        for block in selection.low.block...selection.high.block {
            guard let first = places[block]?.first, let trace = rows[first].trace else {
                continue
            }
            let low = block == selection.low.block ? selection.low.offset : 0
            let high = block == selection.high.block ? selection.high.offset : trace.lines.text.length
            let part = (trace.base + low)..<(trace.base + max(low, high))
            if let wide = rows[first].wide {
                let own = marks.inner[wide] ?? part
                marks.inner[wide] = min(own.lowerBound, part.lowerBound)..<max(own.upperBound, part.upperBound)
            } else {
                let own = marks.selected ?? part
                marks.selected = min(own.lowerBound, part.lowerBound)..<max(own.upperBound, part.upperBound)
            }
        }
        return marks
    }

    /// The wide block at a point, and how far it can scroll.
    func wide(at point: CGPoint) -> (id: Int, most: CGFloat)? {
        sheet.wides.first { $0.value.rect.contains(point) }.map { id, wide in
            (id, max(0, wide.sheet.size.width - wide.rect.width))
        }
    }

    /// Scrolls the block around `spot` sideways until its caret is in view. Whether it moved.
    func reveal(_ spot: NRichSpot) -> Bool {
        guard let index = row(of: spot), let id = rows[index].wide, let wide = sheet.wides[id],
            let caret = caret(spot)
        else {
            return false
        }
        let margin = NMarkdownEditorLook.codeMargin
        let before = shifts[id] ?? 0
        let most = max(0, wide.sheet.size.width - wide.rect.width)
        var next = before
        if caret.minX < wide.rect.minX + margin {
            next -= wide.rect.minX + margin - caret.minX
        } else if caret.minX > wide.rect.maxX - margin {
            next += caret.minX - wide.rect.maxX + margin
        }
        next = min(max(0, next), most)
        shifts[id] = next
        return next != before
    }
}
