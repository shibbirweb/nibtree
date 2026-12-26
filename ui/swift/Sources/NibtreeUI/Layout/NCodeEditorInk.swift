import AppKit
import NibtreeCode
import NibtreeTokens

/// How the letters of a live code editor look.
extension NCodeEditorStore {
    static func shade(_ color: CGColor) -> NSColor { NSColor(cgColor: color) ?? .textColor }

    static let paragraph: NSParagraphStyle = {
        let style = NSMutableParagraphStyle()
        let line = NCodeEditorLook.line
        style.minimumLineHeight = line.height
        style.maximumLineHeight = line.height
        style.tabStops = []
        style.defaultTabInterval = 4 * NCodePage.advance
        return style
    }()

    func attributes(_ ink: NCodeInk) -> [NSAttributedString.Key: Any] {
        var attributes: [NSAttributedString.Key: Any] = [
            .font: NCodePage.font(ink),
            .foregroundColor: Self.shade(palette.cgColor(ink.tone.color)),
            .paragraphStyle: Self.paragraph,
        ]
        if ink.underline {
            attributes[.underlineStyle] = NSUnderlineStyle.single.rawValue
        }
        return attributes
    }
}
