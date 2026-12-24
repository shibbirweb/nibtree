import NibtreeTokens
import SwiftUI

/// Turns a rich document into the page that draws it, in the styles of `markdown.css` and `markdown-rich.css`. It
/// remembers each block's lines, so a key lays out only the block it is typed in.
@MainActor
final class NRichBoxes {
    private struct Kept {
        let block: NRichBlock
        let face: NMarkdownFace
        let lines: NMarkdownLines
    }

    /// What is around a block.
    private struct Place {
        var face: NMarkdownFace
        var lists = 0
        /// Paragraphs in items and cells have no margins.
        var isTight = false
    }

    private var document = NRichDocument()
    var media: NMarkdownMedia?
    private var kept: [Int: Kept] = [:]
    private var next: [Int: Kept] = [:]
    /// Every address there has been, so a link keeps its number.
    var links: [String] = []
    var linkIds: [String: Int] = [:]
    var files: Set<String> = []
    private var diagrams: Set<String> = []
    private var wides = 0
    /// The block that has these lines.
    private(set) var blocks: [ObjectIdentifier: Int] = [:]

    func page(_ document: NRichDocument, media: NMarkdownMedia) -> NMarkdownPage {
        self.document = document
        self.media = media
        next = [:]
        (files, diagrams) = ([], [])
        wides = 0
        blocks = [:]
        let face = NMarkdownView.Variant.document.pageFace
        var boxes = boxes(document.blocks.indices, depth: 0, Place(face: face))
        boxes[0].top = 0
        kept = next
        next = [:]
        return NMarkdownPage(boxes: boxes, links: links, files: files, diagrams: diagrams)
    }

    private func boxes(_ range: Range<Int>, depth: Int, _ place: Place) -> [NMarkdownBox] {
        NRichDocument.groups(document.blocks[range], depth: depth).map { group in
            let block = document.blocks[group.lowerBound]
            guard block.path.count > depth else {
                return box(group.lowerBound, place)
            }
            switch block.path[depth].kind {
            case .quote: return quote(group, depth: depth, place)
            case .list: return list(group, depth: depth, place)
            case .table(let aligns): return table(group, depth: depth, aligns, place)
            case .item, .row, .cell:
                var box = NMarkdownBox(face: place.face)
                box.content = .boxes(boxes(group, depth: depth + 1, place))
                return box
            }
        }
    }

    // MARK: Containers

    private func quote(_ range: Range<Int>, depth: Int, _ place: Place) -> NMarkdownBox {
        var box = NMarkdownBox(face: place.face)
        NMarkdownBuilder(variant: .document).style(quote: &box)
        var inner = boxes(range, depth: depth + 1, Place(face: box.face, lists: place.lists))
        inner[inner.count - 1].bottom = 0
        box.content = .boxes(inner)
        return box
    }

    private func list(_ range: Range<Int>, depth: Int, _ place: Place) -> NMarkdownBox {
        var box = NMarkdownBox(face: place.face)
        let size = box.face.size
        let items = NRichDocument.groups(document.blocks[range], depth: depth + 1)
        let kinds = items.map { document.blocks[$0.lowerBound].path[depth + 1].kind }
        let hasTasks = kinds.contains { $0 != .item(isDone: nil) }
        box.bottom = NMarkdownEditorLook.blockGap
        box.padding.leading =
            hasTasks ? NMarkdownEditorLook.taskIndent(size) : NMarkdownEditorLook.listIndent(size)
        let bullet: NMarkdownBox.Marker = place.lists == 0 ? .disc : place.lists == 1 ? .circle : .square
        var start: Int?
        if case .list(true, let first, _) = document.blocks[range.lowerBound].path[depth].kind {
            start = first
        }
        var inner = place
        inner.lists += 1
        inner.isTight = true
        box.content = .boxes(
            items.enumerated().map { number, group in
                var item = NMarkdownBox(face: place.face)
                item.top = number == 0 ? 0 : NMarkdownEditorLook.itemGap(size)
                item.marker = start.map { NMarkdownBox.Marker.number($0 + number) } ?? bullet
                var own = inner
                if case .item(let isDone?) = kinds[number] {
                    item.marker = .task(document.blocks[group.lowerBound].path[depth + 1].id, isDone: isDone)
                    if isDone {
                        own.face.tone = .textDim
                        own.face.isStruck = true
                    }
                }
                item.content = .boxes(boxes(group, depth: depth + 2, own))
                return item
            })
        return box
    }

    private func table(_ range: Range<Int>, depth: Int, _ aligns: [NRichAlign], _ place: Place) -> NMarkdownBox {
        var rows: [[NMarkdownTable.Cell]] = []
        for row in NRichDocument.groups(document.blocks[range], depth: depth + 1) {
            // The editor's rows are all in one `tbody`, the titles too.
            let isEven = rows.count % 2 == 1
            var cells: [NMarkdownTable.Cell] = []
            for cell in NRichDocument.groups(document.blocks[row], depth: depth + 2) {
                let isTitle = document.blocks[cell.lowerBound].path[depth + 2].kind == .cell(isTitle: true)
                var face = place.face
                face.weight = isTitle ? .semibold : face.weight
                switch cells.count < aligns.count ? aligns[cells.count] : .natural {
                case .natural: face.align = isTitle ? .center : .leading
                case .left: face.align = .leading
                case .center: face.align = .center
                case .right: face.align = .trailing
                }
                cells.append(
                    NMarkdownTable.Cell(
                        boxes: boxes(cell, depth: depth + 3, Place(face: face, lists: place.lists, isTight: true)),
                        fill: isTitle || isEven ? .panelAlt : nil, isFaint: !isTitle))
            }
            rows.append(cells)
        }
        var box = NMarkdownBox(face: place.face)
        box.bottom = NMarkdownEditorLook.blockGap
        let padding = NMarkdownEditorLook.cellPadding
        box.content = .table(
            NMarkdownTable(
                id: wide(), rows: rows, lines: rows.map { _ in nil }, columns: rows.map(\.count).max() ?? 0, gap: 1,
                isRuled: true, paddingX: padding.width, paddingY: padding.height))
        return box
    }

    private func wide() -> Int {
        wides += 1
        return wides - 1
    }

    // MARK: Blocks

    private func box(_ index: Int, _ place: Place) -> NMarkdownBox {
        var box = NMarkdownBox(face: place.face)
        let block = document.blocks[index]
        switch block.kind {
        case .paragraph:
            box.bottom = place.isTight ? 0 : NMarkdownEditorLook.blockGap
            box.content = .lines(lines(index, box.face))
        case .heading(let depth):
            NMarkdownBuilder(variant: .document).style(heading: "h\(min(max(depth, 1), 6))", &box, isFirst: false)
            box.content = .lines(lines(index, box.face))
        case .rule:
            box.bottom = NMarkdownEditorLook.blockGap
            box.rule = 0.25 * box.face.size
            box.atom = index
        case .html(let text):
            style(code: &box)
            box.atom = index
            let span = NMarkdownLines.Span(range: 0..<text.utf16.count, face: box.face)
            let lines = NMarkdownLines(text: text, spans: [span], strut: box.face, wraps: false)
            box.content = .code(lines, id: wide())
        case .code(let info):
            style(code: &box)
            box.content = .code(lines(index, box.face), id: wide())
            let language = info.split(whereSeparator: \.isWhitespace).first.map { String($0) } ?? ""
            box.language = language.isEmpty ? nil : language
            if language == "mermaid" {
                return withDiagram(box, source: block.text.plain, place)
            }
        }
        return box
    }

    private func style(code box: inout NMarkdownBox) {
        box.face.family = .fixed
        box.face.size = GMFontSize.code
        box.face.lineHeight = GMLineHeight.dense
        box.bottom = NMarkdownEditorLook.blockGap
        box.padding = NMarkdownEditorLook.codePadding
    }

    /// `.md-rich-code` around mermaid code, with its diagram under it once it is drawn.
    private func withDiagram(_ code: NMarkdownBox, source: String, _ place: Place) -> NMarkdownBox {
        var code = code
        var diagram = NMarkdownBox(face: place.face)
        var box = NMarkdownBox(face: place.face)
        code.bottom = 0
        diagram.top = NMarkdownEditorLook.diagramGap
        box.bottom = NMarkdownEditorLook.blockGap
        diagrams.insert(source)
        switch media?.diagrams[source] {
        case .drawn(let image):
            diagram.content = .diagram(NMarkdownPicture(image: image, width: nil, height: nil, isFluid: true))
        case .failed(let reason):
            diagram.fill = .danger
            diagram.face.tone = .danger
            let span = NMarkdownLines.Span(range: 0..<reason.utf16.count, face: diagram.face)
            diagram.content = .lines(NMarkdownLines(text: reason, spans: [span], strut: diagram.face, wraps: true))
        case nil:
            diagram.diagram = source
        }
        box.content = .boxes([code, diagram])
        return box
    }

    // MARK: Words

    /// The words of a block, one character for each of the document's. Where a line without any is, there is a space of
    /// no width: it gives the caret its place.
    private func lines(_ index: Int, _ face: NMarkdownFace) -> NMarkdownLines {
        let block = document.blocks[index]
        if let known = kept[block.id], known.block.kind == block.kind, known.block.text == block.text,
            known.face == face {
            next[block.id] = known
            blocks[ObjectIdentifier(known.lines)] = index
            return known.lines
        }
        var units: [UInt16] = []
        var spans: [NMarkdownLines.Span] = []
        var hasImages = false
        for (number, run) in block.text.runs.enumerated() {
            var span = NMarkdownLines.Span(
                range: units.count..<(units.count + run.text.count),
                face: self.face(run.style, in: face, chip: number + 1, isCode: block.isCode))
            if case .image(let address, _, _) = run.atom {
                span.object = image(address)
                hasImages = true
            }
            if let chip = span.face.chip {
                let room = NMarkdownView.Variant.document.chipPadding(chip, size: span.face.size).x
                (span.lead, span.trail) = (room, room)
            }
            units += run.atom == .lineBreak ? [.newline] : run.text
            spans.append(span)
        }
        if units.isEmpty || units.last == .newline {
            let own = self.face(NRichStyle(), in: face, chip: 0, isCode: block.isCode)
            spans.append(NMarkdownLines.Span(range: units.count..<(units.count + 1), face: own))
            units.append(0x200B)
        }
        let lines = NMarkdownLines(
            text: String(decoding: units, as: UTF16.self), spans: spans, strut: face, wraps: !block.isCode)
        if !hasImages {
            next[block.id] = Kept(block: block, face: face, lines: lines)
        }
        blocks[ObjectIdentifier(lines)] = index
        return lines
    }
}
