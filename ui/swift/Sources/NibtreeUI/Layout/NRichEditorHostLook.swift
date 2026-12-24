import NibtreeTokens
import SwiftUI

/// Where the page was laid out, for its drawing.
final class NRichEditorHostState: @unchecked Sendable {
    /// Fractions kept.
    var origin = CGPoint.zero
    var width: CGFloat?
}

/// The status line and the notice over a rich editor's document: RichEditorHost.svelte's `.status` and `.notice`.
struct NRichEditorHostLook: Sendable {
    /// Both lines' boxes at one width, and where the document starts under them.
    struct Flow: Equatable, Sendable {
        /// The status's words.
        var status = CGRect.zero
        /// The notice's box, its border included.
        var notice = CGRect.zero
        var height: CGFloat = 0
    }

    let status: NTextSpec?
    let notice: NTextSpec?
    /// What VoiceOver reads for them.
    let spoken: String
    let state = NRichEditorHostState()

    /// `.notice`'s `1px solid` border, and the space from its edge to its words.
    static let border: CGFloat = 1
    static let inset = CGSize(width: GMSpace.s6 + border, height: GMSpace.s4 + border)

    @MainActor
    init(status: String, notice: String) {
        self.status = status.isEmpty ? nil : Self.words(status, GMTextStyles.body, tone: .textDim)
        self.notice = notice.isEmpty ? nil : Self.words(notice, GMTextStyles.small, tone: .text)
        spoken = [status, notice].filter { !$0.isEmpty }.joined(separator: "\n")
    }

    @MainActor
    private static func words(_ text: String, _ style: GMTextStyle, tone: GMColorToken) -> NTextSpec {
        let font = NTypography.FontKey(style)
        return NTextSpec(
            text: text, font: font, kerning: 0, tabular: false, truncate: false,
            line: NTextMetrics.lineBox(font, lineHeight: nil), tone: tone, strike: false)
    }

    // MARK: Layout

    @MainActor
    private func height(_ words: NTextSpec, in room: CGFloat) -> CGFloat {
        CGFloat(words.layout(width: room).lines.count) * words.line.height
    }

    @MainActor
    func flow(width: CGFloat) -> Flow {
        var flow = Flow()
        // The margin under what is above, which joins the next one's as CSS margins do.
        var margin: CGFloat = 0
        if let status {
            let left = GMRichEditorTokens.statusMarginX
            let room = max(0, width - 2 * left)
            flow.status = CGRect(
                x: left, y: GMRichEditorTokens.statusMarginY, width: room, height: height(status, in: room))
            flow.height = flow.status.maxY
            margin = GMRichEditorTokens.statusMarginY
        }
        if let notice {
            let outer = min(width, GMRichEditorTokens.noticeMaxWidth)
            let room = max(0, outer - 2 * Self.inset.width)
            flow.notice = CGRect(
                x: (width - outer) / 2, y: flow.height + max(margin, GMRichEditorTokens.noticeTop), width: outer,
                height: height(notice, in: room) + 2 * Self.inset.height)
            flow.height = flow.notice.maxY
            margin = 0
        }
        flow.height += margin
        return flow
    }

    /// The left edge and the width of the document's text: `.md-body`'s room inside its padding.
    static func column(width: CGFloat) -> (left: CGFloat, width: CGFloat) {
        let (outer, padding) = (min(width, NMarkdownPage.widest), NMarkdownPage.padding)
        return (
            (width - outer) / 2 + padding.leading, max(0, outer - padding.leading - padding.trailing)
        )
    }

    /// The page's width when nothing limits it, before its document's.
    @MainActor
    var naturalWidth: CGFloat {
        let line = status.map { $0.layout(width: nil).width + 2 * GMRichEditorTokens.statusMarginX } ?? 0
        let box = notice.map { $0.layout(width: nil).width + 2 * Self.inset.width } ?? 0
        return max(line, min(box, GMRichEditorTokens.noticeMaxWidth))
    }

    // MARK: Drawing

    /// Draws both lines on a canvas that starts where the page does.
    @MainActor
    func draw(width: CGFloat, palette: Palette, scale: CGFloat, in cg: CGContext) {
        guard status != nil || notice != nil else {
            return
        }
        // The canvas was rounded to device pixels; the words break at the width their layout had.
        let flow = flow(width: state.width ?? width)
        let origin = state.origin
        cg.saveGState()
        cg.translateBy(
            x: origin.x - (origin.x * scale).rounded() / scale, y: origin.y - (origin.y * scale).rounded() / scale)
        if let status {
            draw(status, in: flow.status, palette: palette, scale: scale, cg)
        }
        if let notice {
            let warning = palette.cgColor(.warning)
            let radius = min(GMRadius.control, flow.notice.width / 2, flow.notice.height / 2)
            cg.addPath(
                CGPath(roundedRect: flow.notice, cornerWidth: radius, cornerHeight: radius, transform: nil))
            cg.setFillColor(warning.copy(alpha: warning.alpha * 0.1) ?? warning)
            cg.fillPath()
            // CSS paints the border over the background, which reaches under it.
            let half = Self.border / 2
            let ring = max(0, radius - half)
            cg.addPath(
                CGPath(
                    roundedRect: flow.notice.insetBy(dx: half, dy: half), cornerWidth: ring, cornerHeight: ring,
                    transform: nil))
            cg.setStrokeColor(warning.copy(alpha: warning.alpha * 0.45) ?? warning)
            cg.setLineWidth(Self.border)
            cg.strokePath()
            let inside = flow.notice.insetBy(dx: Self.inset.width, dy: Self.inset.height)
            draw(notice, in: inside, palette: palette, scale: scale, cg)
        }
        cg.restoreGState()
    }

    @MainActor
    private func draw(_ words: NTextSpec, in box: CGRect, palette: Palette, scale: CGFloat, _ cg: CGContext) {
        guard !box.isNull else {
            return
        }
        cg.saveGState()
        cg.translateBy(x: box.minX, y: box.minY)
        NTextEngine.draw(
            words.layout(width: box.width), line: words.line, color: palette.cgColor(words.tone), strike: nil,
            scale: scale, in: cg)
        cg.restoreGState()
    }
}
