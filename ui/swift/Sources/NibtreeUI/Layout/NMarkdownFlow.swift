import CoreText
import NibtreeTokens
import SwiftUI

/// Places boxes on a sheet like CSS block layout: each as wide as its parent, one under the other, their margins
/// joined.
struct NMarkdownFlow {
    private struct Mark {
        let marker: NMarkdownBox.Marker
        let face: NMarkdownFace
        /// Where the item's words start.
        let left: CGFloat
    }

    let sheet: NMarkdownSheet
    let variant: NMarkdownView.Variant
    /// The folds the reader turned.
    let turned: Set<Int>
    /// Items' marks waiting for their first row.
    private var marks: [Mark] = []

    init(sheet: NMarkdownSheet, variant: NMarkdownView.Variant, turned: Set<Int>) {
        self.sheet = sheet
        self.variant = variant
        self.turned = turned
    }

    /// The boxes under each other from `origin`. `joinsTop` and `joinsBottom` leave the outer margins to the parent.
    /// Returns the height.
    @MainActor
    mutating func place(
        _ boxes: [NMarkdownBox], at origin: CGPoint, width: CGFloat, joinsTop: Bool = false, joinsBottom: Bool = false
    ) -> CGFloat {
        var top = origin.y
        var margin: CGFloat = 0
        for (index, box) in boxes.enumerated() {
            let above = box.above(turned)
            top += index == 0 ? (joinsTop ? 0 : above) : max(margin, above)
            let left = origin.x + box.side + box.indent
            top += place(box, at: CGPoint(x: left, y: top), width: max(0, width - 2 * box.side - box.indent))
            margin = box.below(turned)
        }
        return top + (joinsBottom ? 0 : margin) - origin.y
    }

    @MainActor
    private mutating func place(_ box: NMarkdownBox, at origin: CGPoint, width: CGFloat) -> CGFloat {
        let padding = box.padding
        let left = origin.x + box.bar + padding.leading
        let inside = max(0, width - box.bar - padding.leading - padding.trailing)
        let start = CGPoint(x: left, y: origin.y + padding.top)
        if let marker = box.marker {
            marks.append(Mark(marker: marker, face: box.face, left: left))
        }
        if let line = box.line {
            sheet.anchors.append(NMarkdownAnchor(line: line, top: origin.y))
        }
        for name in box.names where sheet.names[name] == nil {
            sheet.names[name] = origin.y
        }
        var height = box.rule
        switch box.content {
        case .boxes, .fold:
            height = place(
                box.children(turned) ?? [], at: start, width: inside, joinsTop: padding.top == 0,
                joinsBottom: padding.bottom == 0 && !box.isUnderlined)
        case .lines(let lines):
            height = place(lines, at: start, width: inside)
        case .code(let lines, let id):
            height = place(code: lines, id: id, box: box, at: origin, width: width)
        case .table(let table):
            height = place(table, at: start, width: inside)
        case .diagram(let picture):
            let size = picture.size(room: inside)
            let rect = CGRect(origin: CGPoint(x: left + (inside - size.width) / 2, y: start.y), size: size)
            paint(rect, .picture(picture.image))
            height = size.height
        case .none:
            break
        }
        if box.marker != nil, !marks.isEmpty {
            // An item without words still has a line for its mark.
            let metrics = NMarkdownMetrics.of(box.face)
            placeMarks(baseline: start.y + metrics.baseline)
            height = max(height, metrics.height)
        }
        height += padding.top + padding.bottom
        let room = CGRect(x: origin.x, y: origin.y, width: width, height: height)
        if let fill = box.fill {
            paint(room, .fill(fill, alpha: 0.08, radius: GMRadius.control))
        }
        if let source = box.diagram {
            sheet.pending.append(NMarkdownPending(rect: room, media: .diagram(source)))
        }
        if box.rule > 0 {
            paint(CGRect(x: origin.x, y: origin.y, width: width, height: box.rule), .fill(.borderStrong))
        }
        if box.isUnderlined {
            paint(CGRect(x: origin.x, y: origin.y + height, width: width, height: 1), .fill(.borderStrong))
            height += 1
        }
        if box.bar > 0 {
            paint(CGRect(x: origin.x, y: origin.y, width: box.bar, height: height), .fill(.borderStrong))
        }
        return height
    }

    func paint(_ rect: CGRect, _ ink: NMarkdownPaint.Ink) {
        sheet.paints.append(NMarkdownPaint(rect: rect, ink: ink))
    }

    // MARK: Code

    @MainActor
    private mutating func place(
        code lines: NMarkdownLines, id: Int, box: NMarkdownBox, at origin: CGPoint, width: CGFloat
    ) -> CGFloat {
        let padding = box.padding
        let rows = lines.rows(room: nil)
        let height = rows.reduce(0) { $0 + $1.height }
        let whole = (rows.map(\.width).max() ?? 0) + padding.leading + padding.trailing
        let rect = CGRect(x: origin.x, y: origin.y, width: width, height: height + padding.top + padding.bottom)
        if variant == .document {
            paint(rect, .fill(.panelAlt, radius: GMRadius.control))
        }
        let start = CGPoint(x: origin.x + padding.leading, y: origin.y + padding.top)
        if whole <= width + 0.01 {
            return place(lines, at: start, width: whole)
        }
        // The rows of a block that scrolls are on a sheet of their own.
        let page = NMarkdownSheet()
        var flow = NMarkdownFlow(sheet: page, variant: variant, turned: turned)
        _ = flow.place(lines, at: CGPoint(x: padding.leading, y: padding.top), width: whole)
        page.size = CGSize(width: whole, height: rect.height)
        sheet.wides[id] = (rect, page)
        return height
    }

    // MARK: Lines

    @MainActor
    mutating func place(_ lines: NMarkdownLines, at origin: CGPoint, width: CGFloat) -> CGFloat {
        let base = sheet.text.length
        sheet.text.append(lines.text as String)
        sheet.text.append("\n")
        var top = origin.y
        for row in lines.rows(room: width) {
            let free = width - row.width
            let shift: CGFloat =
                switch lines.strut.align {
                case .leading: 0
                case .center: max(0, free / 2)
                case .trailing: max(0, free)
                }
            let baseline = top + row.baseline
            placeMarks(baseline: baseline)
            place(row, of: lines, base: base, left: origin.x + shift, top: top, room: width)
            top += row.height
        }
        return top - origin.y
    }

    @MainActor
    private func place(
        _ row: NMarkdownLines.Row, of lines: NMarkdownLines, base: Int, left: CGFloat, top: CGFloat, room: CGFloat
    ) {
        let baseline = top + row.baseline
        var x = left
        for piece in lines.pieces(row.range) {
            let span = lines.spans[piece.index]
            if let object = span.object {
                x += place(object, face: span.face, x: x, baseline: baseline, room: room)
                continue
            }
            let isFirst = piece.range.lowerBound == span.range.lowerBound
            let isLast = piece.range.upperBound == span.range.upperBound
            let first = span.range.lowerBound
            let local = (piece.range.lowerBound - first)..<(piece.range.upperBound - first)
            let start = lines.offset(piece.index, piece.range.lowerBound)
            let width = lines.offset(piece.index, piece.range.upperBound) - start
            let (lead, trail) = (isFirst ? span.lead : 0, isLast ? span.trail : 0)
            let own = baseline - span.face.raise
            if let chip = span.face.chip {
                // A chip cut by the end of a row, or by other words in it, is only round where it starts and ends.
                paint(
                    chip, face: span.face, x: x, width: lead + width + trail, baseline: own, left: lead > 0,
                    right: trail > 0)
            }
            x += lead
            sheet.words.append(
                NMarkdownSheet.Word(
                    line: lines.line(piece.index, local), left: x, baseline: own, width: width, tone: span.face.tone,
                    top: top, height: row.height,
                    range: (base + piece.range.lowerBound)..<(base + piece.range.upperBound), local: local.lowerBound,
                    link: span.face.link))
            decorate(span.face, x: x, width: width, baseline: own)
            x += width + trail
        }
    }

    @MainActor
    private func decorate(_ face: NMarkdownFace, x: CGFloat, width: CGFloat, baseline: CGFloat) {
        let metrics = NMarkdownMetrics.of(face)
        if face.isStruck {
            let middle = baseline - metrics.xHeight / 2 - 0.5
            paint(CGRect(x: x, y: middle, width: width, height: 1), .fill(face.tone))
        }
        if face.isUnderlined {
            paint(CGRect(x: x, y: baseline + 1, width: width, height: 1), .fill(face.tone))
        }
    }

    @MainActor
    private func paint(
        _ chip: NMarkdownFace.Chip, face: NMarkdownFace, x: CGFloat, width: CGFloat, baseline: CGFloat, left: Bool,
        right: Bool
    ) {
        let metrics = NMarkdownMetrics.of(face)
        let padding = variant.chipPadding(chip, size: face.size)
        let rect = CGRect(
            x: x, y: baseline - metrics.ascent - padding.top, width: width,
            height: metrics.ascent + metrics.descent + padding.top + padding.bottom)
        paint(rect, .fill(.panelAlt, radius: GMRadius.small, left: left, right: right))
        if chip == .key {
            paint(rect, .cap(.borderStrong, radius: GMRadius.small))
        }
    }

    /// Places an object with its margins and returns the room it takes.
    @MainActor
    private func place(
        _ object: NMarkdownObject, face: NMarkdownFace, x: CGFloat, baseline: CGFloat, room: CGFloat
    ) -> CGFloat {
        let box = NMarkdownObjectBox(object, face: face, room: room)
        let rect = CGRect(origin: CGPoint(x: x + box.left, y: baseline - box.above + box.top), size: box.size)
        if let link = face.link {
            sheet.linked.append((rect, link))
        }
        switch object {
        case .note(let text):
            paint(rect, .note(NMarkdownNote(text, face: face)))
        case .waiting(let file, _, _):
            paint(rect, .fill(.panelAlt, radius: GMRadius.small))
            if let file {
                sheet.pending.append(NMarkdownPending(rect: rect, media: .file(file)))
            }
        case .picture(let picture):
            paint(rect, .picture(picture.image))
        case .task(let line, let isDone, let isDocument):
            paint(rect, .task(isDone: isDone, isDocument: isDocument))
            sheet.presses.append((rect, .task(line)))
        case .fold(let id, let isOpen):
            let metrics = NMarkdownMetrics.of(face)
            paint(rect, .fold(isOpen: isOpen != turned.contains(id), face.tone))
            // All of the summary's row turns it.
            let row = CGRect(x: x, y: baseline - metrics.above, width: room, height: metrics.height)
            sheet.presses.append((row, .fold(id)))
        }
        return box.advance
    }

    // MARK: Marks

    @MainActor
    private mutating func placeMarks(baseline: CGFloat) {
        for mark in marks {
            place(mark, baseline: baseline)
        }
        marks = []
    }

    @MainActor
    private func place(_ mark: Mark, baseline: CGFloat) {
        let ascent = Int(NMarkdownMetrics.of(mark.face).ascent)
        let bullet = NBulletMarker.rect(ascent: ascent, baseline: baseline, left: mark.left)
        switch mark.marker {
        case .disc: paint(bullet, .disc(mark.face.tone))
        case .circle: paint(bullet, .circle(mark.face.tone))
        case .square: paint(bullet, .square(mark.face.tone))
        case .number(let number):
            // The browser's marker is the number, a dot and a space, and ends where the words start.
            let font = mark.face.key
            let layout = NTextEngine.layout(
                "\(number). ", font: font, kerning: 0, tabular: true, truncate: false, width: nil)
            guard let line = layout.lines.first else {
                return
            }
            sheet.words.append(
                NMarkdownSheet.Word(
                    line: line, left: mark.left - layout.width, baseline: baseline, width: 0, tone: mark.face.tone,
                    top: baseline, height: 0, range: 0..<0, local: 0, link: nil))
        }
    }
}
