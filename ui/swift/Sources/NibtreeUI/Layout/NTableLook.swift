import NibtreeTokens
import Observation
import SwiftUI

/// A table's sizes and header words, and how it draws its box, header and rows' colors, from Table.svelte's rules.
struct NTableLook: Sendable {
    /// The table's `1px solid` border, and the header's under it.
    static let border: CGFloat = 1
    /// The rows of one canvas in a scrolled table: a drawing much taller than this has no room in a layer.
    static let chunk = 200

    let columns: [NDataColumnWidth]
    let labels: [NTextSpec]
    /// How many rows, the header not counted.
    let count: Int
    let placed = NTablePlaced()

    @MainActor
    init(columns: [NDataColumn], count: Int) {
        let font = NTypography.FontKey(GMTextStyles.body, size: GMFontSize.small, weight: GMFontWeight.semibold)
        let line = NTextMetrics.lineBox(font, lineHeight: nil)
        self.columns = columns.map(\.width)
        labels = columns.map { column in
            NTextSpec(
                text: column.label, font: font, kerning: 0, tabular: false, truncate: false, line: line,
                tone: .textDim, strike: false)
        }
        self.count = count
    }

    // MARK: Sizes

    /// The header and the rows, without the box's border.
    var height: CGFloat { CGFloat(count + 1) * GMTableTokens.rowHeight }

    /// The least width of a row: under it the table scrolls sideways.
    var leastWidth: CGFloat {
        NTableColumns.least(columns, gap: GMTableTokens.gap) + 2 * GMTableTokens.paddingX
    }

    /// The box for the room on offer, which it fills (`flex: 1`), or for its rows where none is given. `fill` is the
    /// widest content of a `fill` column, for a table no width is offered to.
    func boxSize(_ proposal: ProposedViewSize, fill: () -> CGFloat) -> CGSize {
        let offered = { (length: CGFloat?) in length.flatMap { $0.isFinite ? $0 : nil } }
        let width = offered(proposal.width) ?? naturalWidth(fill: fill()) + 2 * Self.border
        return CGSize(width: width, height: offered(proposal.height) ?? height + 2 * Self.border)
    }

    private func naturalWidth(fill: CGFloat) -> CGFloat {
        leastWidth + CGFloat(columns.filter { $0 == .fill }.count) * fill
    }

    /// The widest header label of a `fill` column.
    @MainActor
    var widestFillLabel: CGFloat {
        zip(columns, labels).filter { $0.0 == .fill }.map { $0.1.layout(width: nil).width }.max() ?? 0
    }

    /// Whether the rows are too tall or too wide for a box of `size`.
    func overflows(_ size: CGSize) -> Bool {
        height + 2 * Self.border > size.height + 0.5 || leastWidth + 2 * Self.border > size.width + 0.5
    }

    /// Where each column starts in a row `width` points wide, and its width.
    func tracks(width: CGFloat) -> [(left: CGFloat, width: CGFloat)] {
        let room = max(0, width - 2 * GMTableTokens.paddingX)
        var left = GMTableTokens.paddingX
        return NTableColumns.widths(columns, room: room, gap: GMTableTokens.gap).map { width in
            defer { left += width + GMTableTokens.gap }
            return (left, width)
        }
    }

    /// The top of a row, from the header's.
    func top(_ row: Int) -> CGFloat { CGFloat(row + 1) * GMTableTokens.rowHeight }

    /// The row `y` points under the header's top at rest, if any. A scrolled table's header stays in view and hides
    /// what is `scrolled` under it.
    func row(at y: CGFloat, scrolled: CGFloat = 0) -> Int? {
        guard y >= scrolled + GMTableTokens.rowHeight else {
            return nil
        }
        let row = Int(y / GMTableTokens.rowHeight) - 1
        return (0..<count).contains(row) ? row : nil
    }

    /// The rows by canvas.
    var chunks: [Range<Int>] {
        stride(from: 0, to: count, by: Self.chunk).map { $0..<min($0 + Self.chunk, count) }
    }

    // MARK: Drawing

    /// The whole table but its cells: the box, the header and the rows' colors, inside the box's round corners.
    @MainActor
    func drawWhole(
        selected: Set<Int>, hovered: Int?, size: CGSize, palette: Palette, scale: CGFloat, in cg: CGContext
    ) {
        let border = Self.border
        let origin = placed.origin
        let inside = CGRect(origin: .zero, size: size).insetBy(dx: border, dy: border)
        cg.saveGState()
        cg.addPath(Self.round(inside, radius: GMRadius.control - border))
        cg.clip()
        drawRows(
            0..<count, selected: selected, hovered: hovered, box: inside, origin: origin, palette: palette,
            scale: scale, in: cg)
        drawHeader(box: inside, origin: origin, palette: palette, scale: scale, in: cg)
        cg.restoreGState()
        Self.drawBorder(size: size, palette: palette, in: cg)
    }

    /// The colors of `rows`; `box` starts at the header's top and is as wide as a row. The canvas sits at `origin`
    /// rounded to device pixels, and WebKit puts a background's edges on whole ones too.
    @MainActor
    func drawRows(
        _ rows: Range<Int>, selected: Set<Int>, hovered: Int?, box: CGRect, origin: CGPoint, palette: Palette,
        scale: CGFloat, in cg: CGContext
    ) {
        let edge = Self.edge(origin.y, scale: scale)
        for row in rows {
            // `.item.selected` comes after `.item:hover`, so the pick's color wins.
            let color: GMColorToken? = selected.contains(row) ? .selected : row == hovered ? .hover : nil
            guard let fill = color else {
                continue
            }
            let from = edge(box.minY + top(row))
            let to = edge(box.minY + top(row + 1))
            cg.setFillColor(palette.cgColor(fill))
            cg.fill(CGRect(x: box.minX, y: from, width: box.width, height: to - from))
        }
    }

    /// The header row: its background, the line along its bottom and the labels, each centered on the row.
    @MainActor
    func drawHeader(box: CGRect, origin: CGPoint, palette: Palette, scale: CGFloat, in cg: CGContext) {
        let edge = Self.edge(origin.y, scale: scale)
        let from = edge(box.minY)
        let to = edge(box.minY + GMTableTokens.rowHeight)
        cg.setFillColor(palette.cgColor(.panelAlt))
        cg.fill(CGRect(x: box.minX, y: from, width: box.width, height: to - from))
        cg.setFillColor(palette.cgColor(.borderStrong))
        cg.fill(CGRect(x: box.minX, y: to - Self.border, width: box.width, height: Self.border))
        let shift = CGSize(
            width: origin.x - (origin.x * scale).rounded() / scale,
            height: origin.y - (origin.y * scale).rounded() / scale)
        let tracks = tracks(width: box.width)
        let laid = zip(labels, tracks).map { spec, track in spec.layout(width: track.width) }
        let heights = zip(labels, laid).map { spec, layout in CGFloat(layout.lines.count) * spec.line.height }
        // A label that wraps past the row starts at its top, and the others are centered on that one.
        let line = max(GMTableTokens.rowHeight - Self.border, heights.max() ?? 0)
        for index in laid.indices where !labels[index].text.isEmpty {
            let y = box.minY + (line - heights[index]) / 2 + shift.height
            cg.saveGState()
            cg.translateBy(x: box.minX + tracks[index].left + shift.width, y: y)
            NTextEngine.draw(
                laid[index], line: labels[index].line, color: palette.cgColor(labels[index].tone), strike: nil,
                scale: scale, in: cg, phase: y)
            cg.restoreGState()
        }
    }

    /// The box's border; the table has no background of its own.
    @MainActor
    static func drawBorder(size: CGSize, palette: Palette, in cg: CGContext) {
        let box = CGRect(origin: .zero, size: size)
        cg.addPath(round(box, radius: GMRadius.control))
        cg.addPath(round(box.insetBy(dx: border, dy: border), radius: GMRadius.control - border))
        cg.setFillColor(palette.cgColor(.borderStrong))
        cg.fillPath(using: .evenOdd)
    }

    /// A rounded box; a corner is never rounder than half the box, as Core Graphics asks.
    private static func round(_ box: CGRect, radius: CGFloat) -> CGPath {
        let fitting = max(0, min(radius, box.width / 2, box.height / 2))
        return CGPath(roundedRect: box, cornerWidth: fitting, cornerHeight: fitting, transform: nil)
    }

    /// Puts an edge on whole device pixels in a canvas whose exact place is `origin`.
    private static func edge(_ origin: CGFloat, scale: CGFloat) -> (CGFloat) -> CGFloat {
        let pixel = { (value: CGFloat) in (value * scale).rounded() / scale }
        return { pixel(origin + $0) - pixel(origin) }
    }
}

/// Where a table drawn whole was placed, fractions kept.
final class NTablePlaced: @unchecked Sendable {
    var origin = CGPoint.zero
}

/// How far a scrolled table's rows are under its header, which stays in view.
final class NTableScrolled: @unchecked Sendable {
    var top: CGFloat = 0
}

/// What a table keeps between its bodies. Only the rows' colors read `hovered`, so a move of the pointer does not draw
/// the cells again.
@MainActor
@Observable
final class NTableCore {
    var hovered: Int?
    /// The last row picked without Shift, where a range starts.
    @ObservationIgnored var anchor: String?
    let scrolled = NTableScrolled()

    func hover(_ row: Int?) {
        if hovered != row {
            hovered = row
        }
    }
}
