import AppKit
import CoreText
import NibtreeTokens

/// Draws the rows in view of a terminal, as xterm.js's DOM renderer lays them out: cells of one look are one text, with
/// the letter spacing that puts each character on its column.
@MainActor
struct NTerminalViewLook {
    /// Cells drawn as one text.
    private struct Span {
        var text: String
        var style: NTerminalStyle
        var spacing: CGFloat
        var left: CGFloat
        var width: CGFloat
        var isSelected: Bool
        var isCursor: Bool
    }

    let core: NTerminalCore
    let metrics: NTerminalMetrics
    let palette: Palette
    /// The first line in view.
    let first: Int
    var selection: NTerminalSelection?
    var isFocused = false
    /// Words of an input method that are not typed yet.
    var marked = ""

    private var colors: NTerminalColors { NTerminalColors(palette: palette) }
    private var cellWidth: CGFloat {
        NTerminalPlan.cellWidth(advance: metrics.advance, columns: core.grid.columns)
    }

    /// Draws into a context whose origin is the terminal's top left corner.
    func draw(size: CGSize, scale: CGFloat, in cg: CGContext) {
        cg.setFillColor(palette.cgColor(.termBackground))
        cg.fill(CGRect(origin: .zero, size: size))
        cg.setShouldSmoothFonts(false)
        let grid = core.grid
        for row in 0..<grid.rows where first + row < grid.lines.count {
            let top = CGFloat(row) * metrics.cellHeight
            guard top < size.height else {
                break
            }
            draw(line: first + row, top: top, scale: scale, in: cg)
        }
    }

    private func draw(line index: Int, top: CGFloat, scale: CGFloat, in cg: CGContext) {
        let grid = core.grid
        let cursor = cursorColumn(index)
        let selected = selection?.columns(of: grid.dropped + index, count: grid.columns)
        let spans = self.spans(grid.lines[index], cursor: cursor, selected: selected)
        let row = CGRect(x: 0, y: top, width: 0, height: metrics.cellHeight)
        cg.saveGState()
        defer { cg.restoreGState() }
        // Rows clip their letters, as on the web.
        cg.clip(
            to: CGRect(
                x: 0, y: top, width: CGFloat(grid.columns) * cellWidth, height: metrics.cellHeight))
        for span in spans where !span.isSelected {
            if let paper = colors.paper(span.style) {
                fill(row, span.left, span.width, paper, scale: scale, in: cg)
            }
        }
        if let selected {
            let color = palette.cgColor(isFocused ? .termSelection : .selectedInactive)
            fill(
                row, CGFloat(selected.lowerBound) * cellWidth, CGFloat(selected.count) * cellWidth, color,
                scale: scale, in: cg)
        }
        for span in spans {
            var ink = colors.ink(span.style)
            if span.isCursor {
                ink = drawCursor(span, row: row, ink: ink, scale: scale, in: cg)
            }
            draw(span, ink: ink, top: top, scale: scale, in: cg)
        }
        if cursor != nil, !marked.isEmpty {
            drawMarked(row: row, scale: scale, in: cg)
        }
    }

    /// The left and right edges go on whole device pixels, where WebKit ends a background.
    private func fill(
        _ row: CGRect, _ left: CGFloat, _ width: CGFloat, _ color: CGColor, scale: CGFloat, in cg: CGContext
    ) {
        let start = (left * scale).rounded() / scale
        let end = ((left + width) * scale).rounded() / scale
        cg.setFillColor(color)
        cg.fill(CGRect(x: start, y: row.minY, width: end - start, height: row.height))
    }

    // MARK: Spans

    /// The cursor's column when it is on this line and shows.
    private func cursorColumn(_ index: Int) -> Int? {
        let isShown = core.modes.showsCursor && (core.modes.cursorIsReady || isFocused)
        return isShown && index == core.grid.base + core.grid.y ? min(core.grid.x, core.grid.columns - 1) : nil
    }

    private func spans(_ line: NTerminalLine, cursor: Int?, selected: Range<Int>?) -> [Span] {
        let count = min(line.cells.count, max(line.drawnLength, cursor.map { $0 + 1 } ?? 0))
        let cellWidth = cellWidth
        var spans: [Span] = []
        var left: CGFloat = 0
        for column in 0..<count where line.cells[column].width > 0 {
            let cell = line.cells[column]
            let text = cell.style.marks.contains(.invisible) ? " " : core.clusters.text(cell.code)
            let natural = metrics.width(text, cell.style)
            let spacing = NTerminalPlan.spacing(natural: natural, width: CGFloat(cell.width) * cellWidth)
            let isSelected = selected?.contains(column) ?? false
            let isCursor = column == cursor
            if let last = spans.last, !last.isCursor, !isCursor, last.style == cell.style, last.spacing == spacing,
                last.isSelected == isSelected
            {
                spans[spans.count - 1].text += text
                spans[spans.count - 1].width += natural + spacing
            } else {
                spans.append(
                    Span(
                        text: text, style: cell.style, spacing: spacing, left: left, width: natural + spacing,
                        isSelected: isSelected, isCursor: isCursor))
            }
            left += natural + spacing
        }
        return spans
    }

    private func draw(_ span: Span, ink: CGColor, top: CGFloat, scale: CGFloat, in cg: CGContext) {
        let baseline = ((top + metrics.baseline) * scale).rounded() / scale
        if span.text.contains(where: { $0 != " " }) {
            let string = NSAttributedString(
                string: span.text,
                attributes: [
                    .font: metrics.font(span.style), .kern: span.spacing,
                    NSAttributedString.Key(kCTForegroundColorFromContextAttributeName as String): true,
                ])
            cg.saveGState()
            cg.textMatrix = .identity
            cg.translateBy(x: span.left, y: baseline)
            cg.scaleBy(x: 1, y: -1)
            cg.textPosition = .zero
            cg.setFillColor(ink)
            CTLineDraw(CTLineCreateWithAttributedString(string), cg)
            cg.restoreGState()
        }
        drawLines(span, ink: ink, baseline: baseline, scale: scale, in: cg)
    }

    // MARK: Lines

    private func drawLines(_ span: Span, ink: CGColor, baseline: CGFloat, scale: CGFloat, in cg: CGContext) {
        let font = metrics.font(span.style)
        let box = CGRect(x: span.left, y: baseline, width: span.width, height: 1)
        cg.setFillColor(ink)
        if span.style.marks.contains(.strike) {
            // Centered half the x-height above the baseline, as `NLineBox.strikeOffset`.
            let rise = ((font.xHeight / 2 + 0.5) * scale).rounded() / scale
            cg.fill(box.offsetBy(dx: 0, dy: -rise))
        }
        if span.style.marks.contains(.overline) {
            cg.fill(box.offsetBy(dx: 0, dy: -font.ascender.rounded()))
        }
        guard span.style.underline != .none else {
            return
        }
        let line = box.offsetBy(dx: 0, dy: (-font.underlinePosition).rounded())
        let color = span.isCursor ? ink : colors.line(span.style)
        cg.saveGState()
        cg.setFillColor(color)
        cg.setStrokeColor(color)
        cg.setLineWidth(1)
        switch span.style.underline {
        case .none: break
        case .single: cg.fill(line)
        case .double:
            cg.fill(line)
            cg.fill(line.offsetBy(dx: 0, dy: 2))
        case .curly: drawWave(line, in: cg)
        case .dotted, .dashed:
            let dash: CGFloat = span.style.underline == .dotted ? 1 : 3
            cg.setLineDash(phase: 0, lengths: [dash, dash])
            cg.strokeLineSegments(between: [
                CGPoint(x: line.minX, y: line.midY), CGPoint(x: line.maxX, y: line.midY),
            ])
        }
        cg.restoreGState()
    }

    private func drawWave(_ line: CGRect, in cg: CGContext) {
        let step: CGFloat = 2
        cg.clip(to: line.insetBy(dx: 0, dy: -step))
        cg.move(to: CGPoint(x: line.minX, y: line.midY))
        var x = line.minX
        var isUp = true
        while x < line.maxX {
            cg.addQuadCurve(
                to: CGPoint(x: x + step, y: line.midY),
                control: CGPoint(x: x + step / 2, y: line.midY + (isUp ? -step : step)))
            x += step
            isUp.toggle()
        }
        cg.strokePath()
    }

    // MARK: The cursor

    /// Draws the cursor under its character and gives the character's color.
    private func drawCursor(_ span: Span, row: CGRect, ink: CGColor, scale: CGFloat, in cg: CGContext) -> CGColor {
        let color = palette.cgColor(.termCursor)
        let box = CGRect(x: span.left, y: row.minY, width: span.width, height: row.height)
        guard isFocused else {
            // `outline: 1px` with `outline-offset: -1px`.
            let left = (box.minX * scale).rounded() / scale
            let right = (box.maxX * scale).rounded() / scale
            let edge = CGRect(x: left, y: box.minY, width: right - left, height: box.height)
            cg.setStrokeColor(color)
            cg.setLineWidth(1)
            cg.stroke(edge.insetBy(dx: 0.5, dy: 0.5))
            return ink
        }
        switch core.modes.cursor {
        case .block:
            fill(row, box.minX, box.width, color, scale: scale, in: cg)
            return palette.cgColor(.termBackground)
        case .underline:
            cg.setFillColor(color)
            cg.fill(CGRect(x: box.minX, y: box.maxY - 1, width: box.width, height: 1))
        case .bar:
            cg.setFillColor(color)
            cg.fill(CGRect(x: box.minX, y: box.minY, width: 1, height: box.height))
        }
        return ink
    }

    /// Where the cursor is in the view, or nil when it is scrolled away.
    var cursorBox: CGRect? {
        let row = core.grid.base + core.grid.y - first
        guard (0..<core.grid.rows).contains(row) else {
            return nil
        }
        let column = min(core.grid.x, core.grid.columns - 1)
        return CGRect(
            x: CGFloat(column) * cellWidth, y: CGFloat(row) * metrics.cellHeight, width: cellWidth,
            height: metrics.cellHeight)
    }

    /// The words of an input method, underlined over the cursor.
    private func drawMarked(row: CGRect, scale: CGFloat, in cg: CGContext) {
        guard let left = cursorBox?.minX else {
            return
        }
        var style = NTerminalStyle()
        style.underline = .single
        let width = metrics.width(marked, style)
        fill(row, left, width, palette.cgColor(.termBackground), scale: scale, in: cg)
        let span = Span(
            text: marked, style: style, spacing: 0, left: left, width: width, isSelected: false, isCursor: false)
        draw(span, ink: palette.cgColor(.termForeground), top: row.minY, scale: scale, in: cg)
    }
}
