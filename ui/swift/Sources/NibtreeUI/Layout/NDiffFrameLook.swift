import NibtreeTokens
import SwiftUI

/// Everything a diff frame draws itself: its background, the labels over the sides, and the lines between the sides
/// and around the find bars.
struct NDiffFrameLook: Sendable {
    /// The sides' names; nil without labels.
    let original: NTextSpec?
    let modified: NTextSpec?
    let layout: NDiffFrameLayout
    /// The most points the line between the sides goes down; nil for all of the panes' height.
    var divider: CGFloat?
    let placed = NDiffFramePlaced()

    @MainActor
    init(sideLabels: NDiffSideLabels?, layout: NDiffFrameLayout) {
        let font = NTypography.FontKey(GMTextStyles.body, size: GMFontSize.compact)
        let line = NTextMetrics.lineBox(font, lineHeight: nil)
        let spec = { (text: String) in
            NTextSpec(
                text: text, font: font, kerning: 0, tabular: false, truncate: true, line: line, tone: .textDim,
                strike: false)
        }
        original = sideLabels.map { spec($0.original) }
        modified = sideLabels.map { spec($0.modified) }
        self.layout = layout
    }

    /// The labels' tooltips: one per side, or one for both inline.
    var tips: [String] {
        guard let original, let modified else {
            return []
        }
        return layout == .inline ? ["\(original.text) to \(modified.text)"] : [original.text, modified.text]
    }

    /// What VoiceOver reads for the labels.
    var spoken: String { tips.joined(separator: ", ") }

    /// The frame without its find bars, which `drawFindBars` covers it with.
    @MainActor
    func draw(_ plan: NDiffFramePlan, size: CGSize, palette: Palette, scale: CGFloat, in cg: CGContext) {
        let line = NDiffFramePlan.line
        let top = plan.labelsHeight
        cg.setFillColor(palette.cgColor(.editorBg))
        cg.fill(CGRect(origin: .zero, size: size))
        if plan.layout == .split && plan.connector == nil {
            let left = placed.edge(plan.panes(width: size.width).gap.start, scale: scale)
            let room = max(0, size.height - top)
            cg.setFillColor(palette.cgColor(.borderStrong))
            cg.fill(CGRect(x: left, y: top, width: line, height: min(room, divider ?? room)))
        }
        guard let original, let modified else {
            return
        }
        cg.setFillColor(palette.cgColor(.panelAlt))
        cg.fill(CGRect(x: 0, y: 0, width: size.width, height: top))
        cg.setFillColor(palette.cgColor(.border))
        cg.fill(CGRect(x: 0, y: top - line, width: size.width, height: line))

        let spans = plan.labels(width: size.width)
        let middle = (top - line) / 2
        guard plan.layout == .split else {
            drawJoined(
                original, modified, in: spans.modified, middle: middle, palette: palette, scale: scale, on: cg)
            return
        }
        let gap = (
            left: placed.edge(spans.gap.start, scale: scale), right: placed.edge(spans.gap.end, scale: scale))
        cg.setFillColor(palette.cgColor(.borderStrong))
        // A connector's gap has a line on each side, the sides' own gap is one line.
        cg.fill(CGRect(x: gap.left, y: 0, width: line, height: top - line))
        if plan.connector != nil {
            cg.fill(CGRect(x: gap.right - line, y: 0, width: line, height: top - line))
        }
        draw(original, in: spans.original, middle: middle, palette: palette, scale: scale, on: cg)
        draw(modified, in: spans.modified, middle: middle, palette: palette, scale: scale, on: cg)
    }

    /// The inline label: both names with an arrow between them.
    @MainActor
    private func drawJoined(
        _ original: NTextSpec, _ modified: NTextSpec, in span: NDiffFramePlan.Span, middle: CGFloat,
        palette: Palette, scale: CGFloat, on cg: CGContext
    ) {
        let points = NIconSize.small.points
        let parts = NDiffFramePlan.joined(
            original: original.layout(width: nil).width, modified: modified.layout(width: nil).width, arrow: points,
            room: span.length)
        let moved = { (part: NDiffFramePlan.Span) in
            NDiffFramePlan.Span(start: span.start + part.start, length: part.length)
        }
        draw(original, in: moved(parts.original), middle: middle, palette: palette, scale: scale, on: cg)
        draw(modified, in: moved(parts.modified), middle: middle, palette: palette, scale: scale, on: cg)

        let color = palette.cgColor(.textDim)
        let key = NIconImages.Key(
            name: .arrowRight, points: points, lineWidth: NIconStroke.normal.width, scale: scale, color: color)
        guard let image = NIconImages.image(key, color: color) else {
            return
        }
        let left = placed.edge(moved(parts.gap).start, scale: scale)
        let top = placed.edge(middle - points / 2, scale: scale, vertical: true)
        cg.saveGState()
        // A bitmap's y runs up, the canvas's down.
        cg.translateBy(x: left, y: top + points)
        cg.scaleBy(x: 1, y: -1)
        cg.draw(image, in: CGRect(x: 0, y: 0, width: points, height: points))
        cg.restoreGState()
    }

    @MainActor
    private func draw(
        _ name: NTextSpec, in span: NDiffFramePlan.Span, middle: CGFloat, palette: Palette, scale: CGFloat,
        on cg: CGContext
    ) {
        guard span.length > 0 else {
            return
        }
        let whole = name.layout(width: nil)
        let layout = whole.width <= span.length + 0.01 ? whole : name.layout(width: span.length)
        // SwiftUI put the canvas on whole device pixels; the words keep the fractions WebKit draws at.
        let shift = placed.shift(scale: scale)
        cg.saveGState()
        if layout.width > span.length + 0.01 {
            // Too little room for even one letter and the dots: cut, like the web's `overflow: hidden`.
            cg.clip(
                to: CGRect(x: span.start + shift.width, y: 0, width: span.length, height: GMDiffLabelsTokens.height))
        }
        cg.translateBy(x: span.start + shift.width, y: middle - name.line.height / 2 + shift.height)
        NTextEngine.draw(
            layout, line: name.line, color: palette.cgColor(name.tone), strike: nil, scale: scale, in: cg)
        cg.restoreGState()
    }

    /// The row behind the find bars. A side without one has no line under it.
    @MainActor
    func drawFindBars(_ plan: NDiffFramePlan, size: CGSize, palette: Palette, scale: CGFloat, in cg: CGContext) {
        guard size.height > 0 else {
            return
        }
        let line = NDiffFramePlan.line
        cg.setFillColor(palette.cgColor(.panel))
        cg.fill(CGRect(origin: .zero, size: size))
        let spans = plan.findBars(width: size.width)
        let bottom = size.height - line
        let fill = { (span: NDiffFramePlan.Span, top: CGFloat) in
            let left = placed.edge(span.start, scale: scale)
            let right = placed.edge(span.end, scale: scale)
            cg.fill(CGRect(x: left, y: top, width: right - left, height: size.height - top))
        }
        cg.setFillColor(palette.cgColor(.borderStrong))
        if placed.findsOriginal {
            fill(spans.original, bottom)
        }
        if placed.findsModified {
            fill(spans.modified, bottom)
        }
        if plan.layout == .split {
            fill(spans.gap, plan.connector == nil ? 0 : bottom)
        }
    }
}

/// Where the frame was placed, and which sides have a find bar: written by its layout, read by its drawing.
final class NDiffFramePlaced: @unchecked Sendable {
    var origin = CGPoint.zero
    var findsOriginal = false
    var findsModified = false

    /// What SwiftUI's rounding of the canvas to device pixels took away.
    func shift(scale: CGFloat) -> CGSize {
        CGSize(
            width: origin.x - (origin.x * scale).rounded() / scale,
            height: origin.y - (origin.y * scale).rounded() / scale)
    }

    /// A box edge in the canvas on a whole device pixel of the window, where WebKit draws it.
    func edge(_ value: CGFloat, scale: CGFloat, vertical: Bool = false) -> CGFloat {
        let start = vertical ? origin.y : origin.x
        return ((start + value) * scale).rounded() / scale - (start * scale).rounded() / scale
    }
}
