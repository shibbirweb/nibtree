import NibtreeTokens
import SwiftUI

/// The images and diagrams a preview has so far. The builder asks it, and says what it still needs.
struct NMarkdownMedia {
    enum Picture: Sendable {
        case shown(NCanvasImage)
        case failed(String)
    }

    enum Diagram: Sendable {
        case drawn(NCanvasImage)
        case failed(String)
    }

    let context: NLinkContext
    /// Local images by file path.
    let files: [String: Picture]
    /// Diagrams by their source.
    let diagrams: [String: Diagram]
}

/// Something a page waits for, and where it goes.
struct NMarkdownPending {
    enum Media: Equatable {
        case file(String), diagram(String)
    }

    let rect: CGRect
    let media: Media
}

/// What only a preview has: images by the rules of ui/web's markdown/previewImages.ts, mermaid diagrams, source lines
/// and ids to scroll to.
extension NMarkdownBuilder {
    mutating func previewPicture(
        _ element: NHTMLElement, media: NMarkdownMedia, to words: inout NMarkdownWords, face: NMarkdownFace
    ) {
        let alt = element.attributes["alt"] ?? ""
        let name = alt.isEmpty ? "Image" : alt
        let width = Self.points(element.attributes["width"])
        let height = Self.points(element.attributes["height"])
        func show(_ image: NCanvasImage, in words: inout NMarkdownWords) {
            if image.natural == nil {
                words.add(alt, face: face)
            } else {
                let picture = NMarkdownPicture(image: image, width: width, height: height, isFluid: true)
                words.add(.picture(picture), face: face)
            }
        }
        guard let address = element.attributes["data-gm-src"] ?? element.attributes["src"] else {
            words.add(.waiting(file: nil, width: width, height: height), face: face)
            return
        }
        switch NMarkdownTargets.image(address, media.context) {
        case .data(let url):
            show(NCanvasImage.load(url), in: &words)
        case .remote:
            words.add(.note("\(name): Remote image not loaded"), face: face)
        case .blocked(let reason):
            words.add(.note("\(name): \(reason)"), face: face)
        case .local(let filePath):
            files.insert(filePath)
            switch media.files[filePath] {
            case .shown(let image): show(image, in: &words)
            case .failed(let reason): words.add(.note("\(name): \(reason)"), face: face)
            case nil: words.add(.waiting(file: filePath, width: width, height: height), face: face)
            }
        }
    }

    /// `.md-mermaid`: the drawn diagram, why it could not be drawn, or its source until then.
    mutating func diagram(
        _ element: NHTMLElement, _ box: NMarkdownBox, media: NMarkdownMedia, place: Place
    ) -> NMarkdownBox {
        var box = box
        box.bottom = 16
        let source = Self.words(element.children)
        diagrams.insert(source)
        var inner = NMarkdownBox(face: box.face)
        inner.face.align = .leading
        switch media.diagrams[source] {
        case .drawn(let image):
            box.content = .diagram(NMarkdownPicture(image: image, width: nil, height: nil, isFluid: true))
            return box
        case .failed(let reason):
            inner.face.tone = .danger
            inner = failure("Mermaid: \(reason)", inner)
        case nil:
            inner.face.tone = .textDim
            let pre = NHTMLElement(tag: "pre", children: [.text(source)])
            inner = code(pre, inner, place: place)
            inner.bottom = 0
            box.diagram = source
        }
        box.content = .boxes([inner])
        return box
    }

    /// `.md-mermaid-error`: code that wraps, on a touch of red.
    private func failure(_ text: String, _ box: NMarkdownBox) -> NMarkdownBox {
        var box = box
        box.face.family = .fixed
        box.face.size = GMFontSize.code
        box.face.lineHeight = GMLineHeight.dense
        box.padding = EdgeInsets(top: 12, leading: 16, bottom: 12, trailing: 16)
        box.fill = .danger
        let span = NMarkdownLines.Span(range: 0..<text.utf16.count, face: box.face)
        box.content = .lines(NMarkdownLines(text: text, spans: [span], strut: box.face, wraps: true))
        return box
    }

    /// All the text in `nodes`.
    static func words(_ nodes: [NHTMLNode]) -> String {
        nodes.map { node in
            switch node {
            case .text(let text): text
            case .element(let element): words(element.children)
            }
        }.joined()
    }

    // MARK: Places

    /// Keeps an element's id and name for the next box, which is where a link to them scrolls.
    mutating func collect(_ element: NHTMLElement) {
        guard media != nil else {
            return
        }
        names += [element.attributes["id"], element.attributes["name"]].compactMap { $0 }
    }

    mutating func takeNames() -> [String] {
        defer { names = [] }
        return names
    }

    static func line(_ element: NHTMLElement) -> Int? {
        element.attributes["data-line"].flatMap { Int($0) }
    }
}
