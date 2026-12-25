import NibtreeTokens
import SwiftUI

/// Lists, code, folds and tables.
extension NMarkdownBuilder {
    mutating func list(_ element: NHTMLElement, _ box: NMarkdownBox, place: Place) -> NMarkdownBox {
        var box = box
        let isNumbered = element.tag == "ol"
        let size = box.face.size
        let hasTasks = element.has("contains-task-list")
        if isDocument {
            box.bottom = 16
            box.padding.leading = hasTasks ? 1.4 * size : 2 * size
        } else if isNumbered {
            (box.top, box.bottom) = place.lists > 0 ? (0, 0) : (size, size)
            box.padding.leading = 40
        } else {
            box.bottom = GMSpace.s4
            box.padding.leading = GMSpace.s10
        }
        var inner = place
        inner.lists += 1
        let bullet: NMarkdownBox.Marker = place.lists == 0 ? .disc : place.lists == 1 ? .circle : .square
        var number = element.attributes["start"].flatMap { Int($0) } ?? 1
        var boxes: [NMarkdownBox] = []
        for case .element(let child) in element.children {
            guard child.tag == "li" else {
                boxes += flow([.element(child)], face: box.face, place: inner)
                continue
            }
            var item = NMarkdownBox(face: box.face)
            collect(child)
            item.names = takeNames()
            item.line = Self.line(child)
            item.top = isDocument ? (boxes.isEmpty ? 0 : 0.25 * size) : GMSpace.s1 + 1
            item.bottom = isDocument ? 0 : GMSpace.s1 + 1
            if !(isDocument && child.has("task-list-item")) {
                item.marker = isNumbered ? .number(number) : bullet
            }
            item.content = .boxes(flow(child.children, face: box.face, place: inner))
            number += 1
            boxes.append(item)
        }
        box.content = .boxes(boxes)
        return box
    }

    mutating func code(_ element: NHTMLElement, _ box: NMarkdownBox, place: Place) -> NMarkdownBox {
        var box = box
        box.face.family = .fixed
        box.face.size = GMFontSize.code
        if isDocument {
            box.face.lineHeight = GMLineHeight.dense
            box.bottom = 16
            box.padding = EdgeInsets(top: 12, leading: 16, bottom: 12, trailing: 16)
        } else {
            (box.top, box.bottom) = (box.face.size, box.face.size)
        }
        var words = NMarkdownWords(strut: box.face, isPre: true)
        var inner = place
        inner.isPre = true
        for child in element.children {
            add(child, to: &words, face: box.face, place: inner)
        }
        if let lines = words.lines() {
            box.content = .code(lines, id: wides)
            wides += 1
        }
        return box
    }

    mutating func details(_ element: NHTMLElement, _ box: NMarkdownBox, place: Place) -> NMarkdownBox {
        var box = box
        box.bottom = isDocument ? 16 : 0
        let id = folds
        folds += 1
        var summary: [NHTMLNode] = [.text("Details")]
        var rest = element.children
        let index = rest.firstIndex { node in
            if case .element(let child) = node {
                return child.tag == "summary"
            }
            return false
        }
        if let index, case .element(let own) = rest.remove(at: index) {
            summary = own.children
        }
        var hidden = flow(rest, face: box.face, place: place)
        if isDocument {
            for index in hidden.indices {
                hidden[index].indent = box.face.size
            }
        }
        let isOpen = element.attributes["open"] != nil
        let shown = flow(summary, face: box.face, place: place, summary: .fold(id: id, isOpen: isOpen))
        box.content = .fold(id: id, isOpen: isOpen, summary: shown, rest: hidden)
        return box
    }

    // MARK: Tables

    mutating func table(_ element: NHTMLElement, _ box: NMarkdownBox, place: Place) -> NMarkdownBox {
        var box = box
        box.bottom = isDocument ? 16 : 0
        var rows: [[NMarkdownTable.Cell]] = []
        var lines: [Int?] = []
        for (row, isEven) in Self.rows(element) {
            var cells: [NMarkdownTable.Cell] = []
            for case .element(let cell) in row.children where cell.tag == "td" || cell.tag == "th" {
                var face = box.face
                face.align = Self.align(cell, face.align)
                if cell.tag == "th" {
                    face.weight = isDocument ? .semibold : .bold
                }
                let isShaded = isDocument && (cell.tag == "th" || isEven)
                cells.append(
                    NMarkdownTable.Cell(
                        boxes: flow(cell.children, face: face, place: place), fill: isShaded ? .panelAlt : nil,
                        isFaint: cell.tag == "td"))
            }
            rows.append(cells)
            lines.append(Self.line(row))
        }
        box.content = .table(
            NMarkdownTable(
                id: wides, rows: rows, lines: lines, columns: rows.map(\.count).max() ?? 0,
                gap: isDocument ? 1 : 2, isRuled: isDocument, paddingX: isDocument ? 13 : 1,
                paddingY: isDocument ? 6 : 1))
        wides += 1
        return box
    }

    /// The table's rows, and whether each is an even one of its body.
    private static func rows(_ element: NHTMLElement) -> [(row: NHTMLElement, isEven: Bool)] {
        var rows: [(row: NHTMLElement, isEven: Bool)] = []
        var count = 0
        for case .element(let child) in element.children {
            if child.tag == "tr" {
                count += 1
                rows.append((row: child, isEven: count % 2 == 0))
            } else if ["thead", "tbody", "tfoot"].contains(child.tag) {
                rows += self.rows(child).map { (row: $0.row, isEven: $0.isEven && child.tag == "tbody") }
            }
        }
        return rows
    }
}
