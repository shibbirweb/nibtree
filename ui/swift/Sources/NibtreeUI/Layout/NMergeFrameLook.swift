import NibtreeTokens
import SwiftUI

/// Everything a merge frame draws itself: the titles with the line under them, the panes' background and the lines at
/// the result's sides.
struct NMergeFrameLook: Sendable {
    /// The CSS `1px solid` border and the result's inset shadows.
    static let line: CGFloat = 1
    /// Widths this close are the same.
    private static let slack: CGFloat = 0.01

    let left: NTextSpec
    /// The result's title, with the space before the file name.
    let result: NTextSpec
    let file: NTextSpec
    let right: NTextSpec
    /// The dots of a title that does not fit: in the title's own color, also after a dim file name, as in CSS.
    let dots: NTextSpec
    /// The titles' height with the line under them.
    let titleHeight: CGFloat
    let placed = NDiffFramePlaced()

    @MainActor
    init(labels: NMergeLabels, fileName: String) {
        let font = NTypography.FontKey(GMTextStyles.body, size: GMFontSize.small, weight: GMFontWeight.semibold)
        let line = NTextMetrics.lineBox(font, lineHeight: GMTextStyles.body.lineHeight)
        let spec = { (text: String, tone: GMColorToken) in
            NTextSpec(
                text: text, font: font, kerning: 0, tabular: false, truncate: true, line: line, tone: tone,
                strike: false)
        }
        left = spec(labels.left, .text)
        result = spec(labels.result.isEmpty || fileName.isEmpty ? labels.result : "\(labels.result) ", .text)
        file = spec(fileName, .textDim)
        right = spec(labels.right, .text)
        dots = spec("\u{2026}", .text)
        // Titles without any words have no line of text, only their padding.
        let isEmpty = [labels.left, labels.result, fileName, labels.right].allSatisfy(\.isEmpty)
        titleHeight = (isEmpty ? 0 : line.height) + 2 * GMMergeViewTokens.labelPaddingY + Self.line
    }

    /// What VoiceOver reads for the titles.
    var spoken: String {
        [left.text, result.text + file.text, right.text].filter { !$0.isEmpty }.joined(separator: ", ")
    }

    func tip(_ side: NConnectorSide) -> String { side == .left ? left.text : right.text }

    @MainActor
    func draw(_ plan: NMergeFramePlan, size: CGSize, palette: Palette, scale: CGFloat, in cg: CGContext) {
        let line = Self.line
        cg.setFillColor(palette.cgColor(.editorBg))
        cg.fill(CGRect(origin: .zero, size: size))
        cg.setFillColor(palette.cgColor(.panelAlt))
        cg.fill(CGRect(x: 0, y: 0, width: size.width, height: titleHeight))
        cg.setFillColor(palette.cgColor(.borderStrong))
        cg.fill(CGRect(x: 0, y: titleHeight - line, width: size.width, height: line))

        let pane = plan.panes(width: size.width).result
        let height = size.height - titleHeight
        if pane.length > 0 && height > 0 {
            let start = placed.edge(pane.start, scale: scale)
            let end = placed.edge(pane.end, scale: scale)
            cg.fill(CGRect(x: start, y: titleHeight, width: line, height: height))
            cg.fill(CGRect(x: end - line, y: titleHeight, width: line, height: height))
        }

        let titles = plan.titles(width: size.width)
        draw([left], in: titles.left, align: 0, palette: palette, scale: scale, on: cg)
        draw([result, file], in: titles.result, align: 0.5, palette: palette, scale: scale, on: cg)
        draw([right], in: titles.right, align: 1, palette: palette, scale: scale, on: cg)
    }

    /// One title's words, one after the other. `align` is the part of the free room before them: 0 at the start, 1 at
    /// the end. Words that do not fit start at the title's start and are cut, with dots after them.
    @MainActor
    private func draw(
        _ words: [NTextSpec], in span: NMergeFramePlan.Span, align: CGFloat, palette: Palette, scale: CGFloat,
        on cg: CGContext
    ) {
        guard span.length > 0 else {
            return
        }
        // SwiftUI put the canvas on whole device pixels; the words keep the fractions WebKit draws at.
        let shift = placed.shift(scale: scale)
        let top = GMMergeViewTokens.labelPaddingY + shift.height
        cg.saveGState()
        defer { cg.restoreGState() }
        let paint = { (layout: NTextEngine.Layout, spec: NTextSpec, start: CGFloat) in
            cg.saveGState()
            cg.translateBy(x: span.start + shift.width + start, y: top)
            NTextEngine.draw(
                layout, line: spec.line, color: palette.cgColor(spec.tone), strike: nil, scale: scale, in: cg)
            cg.restoreGState()
        }

        let layouts = words.map { $0.layout(width: nil) }
        let total = layouts.reduce(0) { $0 + $1.width }
        guard total > span.length + Self.slack else {
            var start = (span.length - total) * align
            for (layout, spec) in zip(layouts, words) {
                paint(layout, spec, start)
                start += layout.width
            }
            return
        }
        // Too little room for even one letter and the dots: cut, like the web's `overflow: hidden`.
        cg.clip(to: CGRect(x: span.start + shift.width, y: 0, width: span.length, height: titleHeight))
        let end = dots.layout(width: nil)
        var start: CGFloat = 0
        for (layout, spec) in zip(layouts, words) {
            if start + layout.width + end.width <= span.length + Self.slack {
                paint(layout, spec, start)
                start += layout.width
                continue
            }
            // A bit less than its own width, so a name that fits alone, but not with the dots, is cut too.
            let room = span.length - start
            let cut = spec.layout(width: max(0, min(room, layout.width - 5 * Self.slack)))
            if spec.tone == dots.tone {
                paint(cut, spec, start)
            } else if cut.width > room + Self.slack {
                paint(end, dots, start)
            } else {
                let kept = cut.width - end.width
                cg.saveGState()
                cg.clip(to: CGRect(x: span.start + shift.width + start, y: 0, width: kept, height: titleHeight))
                paint(cut, spec, start)
                cg.restoreGState()
                paint(end, dots, start + kept)
            }
            return
        }
    }
}
