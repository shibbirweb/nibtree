import NibtreeTokens
import SwiftUI

/// What a preview shows in place of an image it does not load: `.md-image-placeholder` in markdown.css, a small dashed
/// box in the line, whose words wrap when it is wider than the page.
struct NMarkdownNote {
    private static let padding = CGSize(width: 8, height: 2)
    private static let border: CGFloat = 1
    private static let inset = CGSize(width: padding.width + border, height: padding.height + border)

    private let words: NTextSpec

    @MainActor
    init(_ text: String, face: NMarkdownFace) {
        let font = NTypography.FontKey(
            GMTextStyles.body, size: 0.85 * face.size, weight: face.weight, italic: face.isItalic)
        words = NTextSpec(
            text: text, font: font, kerning: 0, tabular: false, truncate: false,
            line: NTextMetrics.lineBox(font, lineHeight: GMLineHeight.loose), tone: .textDim, strike: false)
    }

    @MainActor
    private func layout(width: CGFloat?) -> NTextEngine.Layout {
        words.layout(width: width.map { max(0, $0 - 2 * Self.inset.width) })
    }

    @MainActor
    func size(room: CGFloat?) -> CGSize {
        let layout = layout(width: room)
        // Words that wrap take the whole line, as an inline block does.
        let wrapped = layout.lines.count > 1 ? room : nil
        let width = max(wrapped ?? layout.width + 2 * Self.inset.width, 2 * Self.inset.width)
        return CGSize(
            width: width, height: CGFloat(layout.lines.count) * words.line.height + 2 * Self.inset.height)
    }

    /// From its top to the baseline of its last line, which stands on the baseline of the words around it.
    @MainActor
    func baseline(room: CGFloat?) -> CGFloat {
        let above = CGFloat(layout(width: room).lines.count - 1) * words.line.height
        return Self.inset.height + above + words.line.baseline
    }

    /// Draws it in `box`, on whole pixels; `exact` is the box before it was rounded.
    @MainActor
    func draw(in box: CGRect, exact: CGRect, palette: Palette, scale: CGFloat, _ cg: CGContext) {
        let radius = max(0, min(GMRadius.small, box.width / 2, box.height / 2))
        cg.setFillColor(palette.cgColor(.panelAlt))
        cg.addPath(CGPath(roundedRect: box, cornerWidth: radius, cornerHeight: radius, transform: nil))
        cg.fillPath()
        NDashedBorder.draw(
            box, radius: radius, width: Self.border, color: palette.cgColor(.borderStrong), in: cg)
        cg.saveGState()
        cg.translateBy(x: exact.minX + Self.inset.width, y: box.minY + Self.inset.height)
        NTextEngine.draw(
            layout(width: exact.width), line: words.line, color: palette.cgColor(words.tone), strike: nil,
            scale: scale, in: cg)
        cg.restoreGState()
    }
}
