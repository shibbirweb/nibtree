import NibtreeTokens
import SwiftUI

/// Headings, paragraphs, quotes and the other blocks, with their margins and faces.
extension NMarkdownBuilder {
    /// `align="center"` or `style="text-align: center"`.
    static func align(_ element: NHTMLElement, _ outer: NMarkdownFace.Align) -> NMarkdownFace.Align {
        let style = (element.attributes["style"] ?? "").lowercased().filter { !$0.isWhitespace }
        let written = style.components(separatedBy: "text-align:").dropFirst().first?.prefix { $0 != ";" }
        let word = written.map { String($0) } ?? element.attributes["align"]?.lowercased()
        switch word ?? (element.tag == "center" || element.tag == "th" ? "center" : "") {
        case "center": return .center
        case "right", "end": return .trailing
        case "left", "start": return .leading
        default: return outer
        }
    }

    mutating func block(
        _ element: NHTMLElement, face outer: NMarkdownFace, place: Place, isFirst: Bool
    ) -> NMarkdownBox {
        var face = outer
        face.align = Self.align(element, outer.align)
        var box = NMarkdownBox(face: face)
        if let media, element.has("md-mermaid") {
            return diagram(element, box, media: media, place: place)
        }
        switch element.tag {
        case "h1", "h2", "h3", "h4", "h5", "h6":
            style(heading: element.tag, &box, isFirst: isFirst)
        case "ul", "ol", "menu":
            return list(element, box, place: place)
        case "blockquote":
            style(quote: &box)
        case "pre":
            return code(element, box, place: place)
        case "hr":
            box.bottom = isDocument ? 16 : 0.5 * face.size
            box.top = isDocument ? 0 : 0.5 * face.size
            box.rule = isDocument ? 0.25 * face.size : 1
            return box
        case "table":
            return table(element, box, place: place)
        case "details":
            return details(element, box, place: place)
        case "p":
            box.bottom = isDocument ? 16 : GMSpace.s4
        case "figure", "dl":
            box.top = face.size
            box.bottom = face.size
            box.side = element.tag == "figure" ? 40 : 0
        case "dd":
            box.padding.leading = 40
        default:
            break
        }
        var boxes = flow(element.children, face: box.face, place: place)
        if element.tag == "blockquote", isDocument, let last = boxes.indices.last {
            boxes[last].bottom = 0
        }
        box.content = .boxes(boxes)
        return box
    }

    private func style(heading tag: String, _ box: inout NMarkdownBox, isFirst: Bool) {
        let depth = Int(tag.dropFirst()) ?? 1
        let size = box.face.size
        if isDocument {
            let factors: [CGFloat] = [2, 1.5, 1.25, 1, 0.875, 0.85]
            box.face.size = size * factors[depth - 1]
            box.face.weight = .semibold
            box.face.lineHeight = GMLineHeight.dense
            box.face.tone = depth == 6 ? .textDim : box.face.tone
            (box.top, box.bottom) = (24, 16)
            box.isUnderlined = depth <= 2
            box.padding.bottom = depth <= 2 ? 0.3 * box.face.size : 0
            return
        }
        box.face.weight = .bold
        if depth >= 3 {
            (box.top, box.bottom) = (isFirst && depth <= 4 ? 0 : GMSpace.s7, GMSpace.s3)
            box.face.size = GMFontSize.ui
        } else {
            // The browser's own h1 and h2 in an article.
            box.face.size = size * 1.5
            (box.top, box.bottom) = (0.83 * box.face.size, 0.83 * box.face.size)
        }
    }

    private func style(quote box: inout NMarkdownBox) {
        let size = box.face.size
        if isDocument {
            box.bottom = 16
            box.bar = 0.25 * size
            box.padding.leading = size
            box.padding.trailing = size
            box.face.tone = .textDim
        } else {
            (box.top, box.bottom, box.side) = (size, size, 40)
        }
    }
}
