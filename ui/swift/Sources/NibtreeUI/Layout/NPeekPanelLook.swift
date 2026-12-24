import NibtreeTokens
import SwiftUI

/// Everything a peek panel draws, worked out once from its props as PeekPanel.svelte's classes do.
struct NPeekPanelLook: Sendable {
    /// The lines above and below the panel and under its header: PeekPanel.svelte's 1px borders.
    nonisolated static let edge: CGFloat = 1

    let title: NTextSpec
    let detail: NTextSpec?
    let tone: NPeekPanelTone
    let height: CGFloat
    let placed = NPeekPanelPlaced()

    @MainActor
    init(title: String, detail: String?, tone: NPeekPanelTone, height: NPeekPanelHeight) {
        let font = NTypography.FontKey(GMTextStyles.body, size: GMFontSize.compact)
        let line = NTextMetrics.lineBox(font, lineHeight: nil)
        self.title = NTextSpec(
            text: title, font: font, kerning: 0, tabular: false, truncate: false, line: line, tone: .text,
            strike: false)
        // An empty detail is none, as on the web.
        self.detail = detail.flatMap { text in
            text.isEmpty
                ? nil
                : NTextSpec(
                    text: text, font: font, kerning: 0, tabular: false, truncate: true, line: line, tone: .textDim,
                    strike: false)
        }
        self.tone = tone
        self.height = height.points
    }

    /// The content's room, between the header and the line below.
    var bodyTop: CGFloat { Self.edge + GMPeekPanelTokens.headerHeight }
    var bodyHeight: CGFloat { max(0, height - bodyTop - Self.edge) }

    /// The middle of the header's items, above the line under it.
    var middle: CGFloat { Self.edge + (GMPeekPanelTokens.headerHeight - Self.edge) / 2 }

    /// What VoiceOver reads for the header's words.
    var spoken: String {
        detail.map { "\(title.text), \($0.text)" } ?? title.text
    }

    @MainActor
    func draw(size: CGSize, palette: Palette, scale: CGFloat, in cg: CGContext) {
        let edge = Self.edge
        cg.setFillColor(palette.cgColor(.editorBg))
        cg.fill(CGRect(origin: .zero, size: size))
        cg.setFillColor(palette.cgColor(.panelAlt))
        cg.fill(CGRect(x: 0, y: edge, width: size.width, height: GMPeekPanelTokens.headerHeight))
        cg.setFillColor(palette.cgColor(tone.token))
        for top in [0, bodyTop - edge, size.height - edge] {
            cg.fill(CGRect(x: 0, y: top, width: size.width, height: edge))
        }
        // SwiftUI put the canvas on whole device pixels; the words keep the fractions WebKit draws at.
        let origin = placed.origin
        let left = origin.x - (origin.x * scale).rounded() / scale
        let top = origin.y - (origin.y * scale).rounded() / scale + middle
        draw(title, x: left + GMPeekPanelTokens.paddingX, middle: top, palette: palette, scale: scale, in: cg)
        guard let detail, let span = placed.detail, span.length > 0 else {
            return
        }
        cg.saveGState()
        if let layout = detail.state.layout, layout.width > span.length + 0.01 {
            // Too little room for even one letter and the dots: cut, like the web's `overflow: hidden`.
            cg.clip(to: CGRect(x: left + span.start, y: 0, width: span.length, height: size.height))
        }
        draw(detail, x: left + span.start, middle: top, palette: palette, scale: scale, in: cg)
        cg.restoreGState()
    }

    @MainActor
    private func draw(
        _ spec: NTextSpec, x: CGFloat, middle: CGFloat, palette: Palette, scale: CGFloat, in cg: CGContext
    ) {
        guard let layout = spec.state.layout else {
            return
        }
        cg.saveGState()
        cg.translateBy(x: x, y: middle - spec.line.height / 2)
        NTextEngine.draw(
            layout, line: spec.line, color: palette.cgColor(spec.tone), strike: nil, scale: scale, in: cg)
        cg.restoreGState()
    }
}

/// Where the panel and its detail were placed.
final class NPeekPanelPlaced: @unchecked Sendable {
    var origin = CGPoint.zero
    var detail: NPeekPanelLogic.Span?
}

/// The panel's box: the face under all of it, the content below the header, and the actions at the header's end. The
/// first subview is the face, the second the content, the rest the actions.
struct NPeekPanelLayout: Layout {
    let look: NPeekPanelLook

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width.flatMap { $0.isFinite ? $0 : nil } ?? MainActor.assumeIsolated {
            natural(subviews)
        }
        return CGSize(width: width, height: look.height)
    }

    /// The width with nothing cut: the header's items or the content, whichever is wider.
    @MainActor
    private func natural(_ subviews: Subviews) -> CGFloat {
        let header = NPeekPanelLogic.natural(
            title: look.title.layout(width: nil).width, detail: look.detail?.layout(width: nil).width,
            actions: subviews.dropFirst(2).map { $0.sizeThatFits(.unspecified).width })
        let content = subviews.count > 1 ? subviews[1].sizeThatFits(.unspecified).width : 0
        return max(header, content)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        guard subviews.count > 1 else {
            return
        }
        let actions = subviews.dropFirst(2)
        let sizes = actions.map { $0.sizeThatFits(.unspecified) }
        let row = MainActor.assumeIsolated { layOut(actions: sizes.map(\.width), width: bounds.width) }
        look.placed.origin = bounds.origin
        look.placed.detail = row.detail
        subviews[0].place(at: bounds.origin, anchor: .topLeading, proposal: ProposedViewSize(bounds.size))
        subviews[1].place(
            at: CGPoint(x: bounds.minX, y: bounds.minY + look.bodyTop), anchor: .topLeading,
            proposal: ProposedViewSize(width: bounds.width, height: look.bodyHeight))
        for (action, (size, span)) in zip(actions, zip(sizes, row.actions)) {
            action.place(
                at: CGPoint(x: bounds.minX + span.start, y: bounds.minY + look.middle), anchor: .leading,
                proposal: ProposedViewSize(width: span.length, height: size.height))
        }
    }

    /// Lays the words out for a panel `width` wide and gives the header's items their places.
    @MainActor
    private func layOut(actions: [CGFloat], width: CGFloat) -> NPeekPanelLogic.Row {
        let title = look.title.layout(width: nil)
        look.title.state.layout = title
        let detail = look.detail?.layout(width: nil)
        let row = NPeekPanelLogic.row(title: title.width, detail: detail?.width, actions: actions, width: width)
        if let spec = look.detail, let detail, let span = row.detail {
            spec.state.layout = detail.width <= span.length + 0.01 ? detail : spec.layout(width: span.length)
        }
        return row
    }
}
