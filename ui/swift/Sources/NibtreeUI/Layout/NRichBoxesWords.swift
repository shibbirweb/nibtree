import NibtreeTokens
import SwiftUI

/// The faces of words, and the images between them.
extension NRichBoxes {
    func face(_ style: NRichStyle, in outer: NMarkdownFace, chip: Int, isCode: Bool) -> NMarkdownFace {
        var face = outer
        if isCode {
            face.family = .code
            return face
        }
        if style.marks.contains(.bold) {
            face.embolden()
        }
        face.isItalic = face.isItalic || style.marks.contains(.italic)
        face.isStruck = face.isStruck || style.marks.contains(.strike)
        if style.marks.contains(.code) {
            face.family = .code
            face.size *= 0.875
            face.chip = .code
            face.chipId = chip
        }
        if let link = style.link {
            face.tone = .accent
            face.link = linkId(link.address)
        }
        return face
    }

    private func linkId(_ address: String) -> Int {
        if let known = linkIds[address] {
            return known
        }
        links.append(address)
        linkIds[address] = links.count - 1
        return links.count - 1
    }

    /// `imageView` in richNodeViews.ts: only `data:` images and local ones are shown.
    func image(_ address: String) -> NMarkdownObject {
        guard let media else {
            return .blocked
        }
        var image: NCanvasImage?
        switch NMarkdownTargets.image(address, media.context) {
        case .data(let url):
            image = NCanvasImage.load(url)
        case .local(let filePath):
            files.insert(filePath)
            switch media.files[filePath] {
            case .shown(let shown): image = shown
            case .failed: break
            case nil: return .waiting(file: filePath, width: nil, height: nil)
            }
        case .remote, .blocked: break
        }
        guard let image, image.natural != nil else {
            return .blocked
        }
        return .picture(NMarkdownPicture(image: image, width: nil, height: nil, isFluid: true))
    }
}
