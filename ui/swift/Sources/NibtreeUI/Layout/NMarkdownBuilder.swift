import NibtreeTokens
import SwiftUI

/// Turns a page's elements into boxes with the styles of ui/web's `markdown.css` (`document`) and
/// `markdown-notes.css` (`notes`), and the browser's own where those say nothing.
///
/// `:is(p, ul, ..., .md-mermaid)` in markdown.css weighs as much as its heaviest part, a class, so its margins win
/// over the later `li > ul`, `li > p` and `hr` rules. A nested list keeps 16 points below it on the web, and here.
struct NMarkdownBuilder {
    /// Where an element is.
    struct Place {
        var lists = 0
        var isPre = false
    }

    private static let blocks: Set<String> = [
        "address", "article", "aside", "blockquote", "center", "dd", "details", "div", "dl", "dt", "fieldset",
        "figcaption", "figure", "footer", "form", "h1", "h2", "h3", "h4", "h5", "h6", "header", "hr", "li", "main",
        "menu", "nav", "ol", "p", "pre", "section", "table", "ul",
    ]

    let variant: NMarkdownView.Variant
    /// A preview's images and diagrams; nil in a MarkdownView.
    let media: NMarkdownMedia?
    private(set) var links: [String] = []
    /// How many blocks may scroll sideways, chips and folds there are so far.
    var wides = 0
    private var chips = 0
    var folds = 0
    /// The local images and the diagrams a preview's page has, and the ids waiting for a box.
    var files: Set<String> = []
    var diagrams: Set<String> = []
    var names: [String] = []

    init(variant: NMarkdownView.Variant, media: NMarkdownMedia? = nil) {
        self.variant = variant
        self.media = media
    }

    var isDocument: Bool { variant == .document }

    mutating func page(_ nodes: [NHTMLNode]) -> [NMarkdownBox] {
        flow(nodes, face: variant.pageFace, place: Place())
    }

    // MARK: Flow

    /// The blocks in `nodes`; words between them get a block of their own.
    mutating func flow(
        _ nodes: [NHTMLNode], face: NMarkdownFace, place: Place, summary: NMarkdownObject? = nil
    ) -> [NMarkdownBox] {
        var boxes: [NMarkdownBox] = []
        var words = NMarkdownWords(strut: face, isPre: place.isPre)
        if let summary {
            words.add(summary, face: face)
        }
        var elements = 0
        for node in nodes {
            guard case .element(let element) = node, Self.holdsBlocks(element) else {
                add(node, to: &words, face: face, place: place)
                if case .element = node {
                    elements += 1
                }
                continue
            }
            close(&words, into: &boxes, face: face, place: place)
            collect(element)
            if Self.blocks.contains(element.tag), !element.has("md-block") {
                let names = takeNames()
                var box = block(element, face: face, place: place, isFirst: elements == 0)
                (box.names, box.line) = (names, Self.line(element))
                boxes.append(box)
            } else {
                var inner = flow(
                    element.children, face: inline(element, in: face, place: place), place: place)
                if element.has("md-block"), elements == 0, !inner.isEmpty {
                    inner[0].top = 0
                }
                boxes += inner
            }
            elements += 1
        }
        close(&words, into: &boxes, face: face, place: place)
        return boxes
    }

    private mutating func close(
        _ words: inout NMarkdownWords, into boxes: inout [NMarkdownBox], face: NMarkdownFace, place: Place
    ) {
        if let lines = words.lines() {
            boxes.append(NMarkdownBox(names: takeNames(), face: face, content: .lines(lines)))
        }
        words = NMarkdownWords(strut: face, isPre: place.isPre)
    }

    /// Whether an element is a block, or an inline one around blocks (a link around a heading).
    private static func holdsBlocks(_ element: NHTMLElement) -> Bool {
        blocks.contains(element.tag) || element.children.contains { child in
            if case .element(let inner) = child {
                return holdsBlocks(inner)
            }
            return false
        }
    }

    // MARK: Words

    /// The face of an inline element's words, with its link when it has one.
    private mutating func inline(
        _ element: NHTMLElement, in outer: NMarkdownFace, place: Place
    ) -> NMarkdownFace {
        chips += 1
        var face = variant.face(element, in: outer, isPre: place.isPre, chipId: chips)
        if element.tag == "a", let address = element.attributes["href"] {
            face.link = links.count
            face.tone = .accent
            // Release notes keep the browser's underline.
            face.isUnderlined = !isDocument
            links.append(address)
        }
        return face
    }

    mutating func add(
        _ node: NHTMLNode, to words: inout NMarkdownWords, face: NMarkdownFace, place: Place
    ) {
        guard case .element(let element) = node else {
            if case .text(let text) = node {
                words.add(text, face: face)
            }
            return
        }
        collect(element)
        switch element.tag {
        case "br":
            words.lineBreak(face: face)
        case "img":
            if let media {
                previewPicture(element, media: media, to: &words, face: face)
            } else {
                addPicture(element, to: &words, face: face)
            }
        case "input":
            if element.attributes["type"] == "checkbox" {
                let line = element.attributes["data-task-line"].flatMap { Int($0) } ?? -1
                let isDone = element.attributes["checked"] != nil
                words.add(.task(line: line, isDone: isDone, isDocument: isDocument), face: face)
            }
        default:
            let own = inline(element, in: face, place: place)
            let chip = own.chipId != face.chipId ? own.chip : nil
            let room = chip.map { variant.chipPadding($0, size: own.size).x } ?? 0
            if chip != nil {
                words.openChip(room)
            }
            for child in element.children {
                add(child, to: &words, face: own, place: place)
            }
            if chip != nil {
                words.closeChip(room, face: own)
            }
        }
    }

    /// An image, or its text when there is no image to show: only `data:` and `file:` ones are read.
    private func addPicture(_ element: NHTMLElement, to words: inout NMarkdownWords, face: NMarkdownFace) {
        let image = element.attributes["src"].map(NCanvasImage.load)
        if let image, image.natural != nil {
            let picture = NMarkdownPicture(
                image: image, width: Self.points(element.attributes["width"]),
                height: Self.points(element.attributes["height"]), isFluid: isDocument)
            words.add(.picture(picture), face: face)
        } else if let text = element.attributes["alt"], !text.isEmpty {
            words.add(text, face: face)
        }
    }

    static func points(_ text: String?) -> CGFloat? {
        text.flatMap { Double($0.replacingOccurrences(of: "px", with: "")) }.map { CGFloat($0) }
    }
}
