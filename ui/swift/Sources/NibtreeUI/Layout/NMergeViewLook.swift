import NibtreeTokens
import SwiftUI

/// Everything a merge's pane draws beside its words, worked out as MergeView.svelte's editor extensions do
/// (`editor/chunks.ts`, `mergeGutters.ts` and `mergeGutterTheme.ts`). The resting canvas and the live pane both draw
/// with it.
@MainActor
struct NMergePaneLook {
    typealias Action = NMergeConnectorLook.Action

    /// One button of a chunk: what it does, the row it is on and its place there, from the left.
    struct Button: Equatable, Sendable {
        let index: Int
        let kind: NChunkKind
        let action: Action
        let row, place: Int
        /// The result is on the right, where Apply's arrow points.
        let pointsRight: Bool
    }

    /// The CSS `inset 0 1px 0` shadows at a chunk's first and last line.
    nonisolated static let edge: CGFloat = 1
    nonisolated static let paddingY = NCodeEditorLook.paddingY
    nonisolated static let codeLeft = NCodeEditorLook.codeLeft
    nonisolated static let codeRight = NCodeEditorLook.codeRight

    let pane: NMergePane
    /// The lines of its text.
    let lines: Int
    let line = NCodeEditorLook.line
    let tints: [NMergeTint]
    let buttons: [Button]
    /// The line numbers' column.
    let numbersWidth: CGFloat
    /// The column of the chunks' buttons, 0 without any handler.
    let buttonsWidth: CGFloat

    /// `actions` are the buttons of each chunk, from left to right.
    init(pane: NMergePane, chunks: [NMergeChunk], actions: [Action], lines: Int) {
        self.pane = pane
        self.lines = lines
        tints = NMergeTint.all(chunks, in: pane, count: lines)
        // A gap has no line to put buttons on, as on the web.
        buttons = actions.isEmpty ? [] : chunks.enumerated().flatMap { index, chunk -> [Button] in
            let range = chunk[pane]
            if range.isEmpty {
                return []
            }
            let row = max(0, min(range.lowerBound, lines - 1))
            return actions.enumerated().map { place, action in
                Button(
                    index: index, kind: chunk.kind, action: action, row: row, place: place, pointsRight: pane == .left)
            }
        }
        numbersWidth = NCodeEditorLook.gutter(lines: lines)
        buttonsWidth = Self.buttonsWidth(actions.count, isUsed: !buttons.isEmpty)
    }

    /// The column's least width, or more when a chunk's buttons need it.
    nonisolated static func buttonsWidth(_ count: Int, isUsed: Bool) -> CGFloat {
        guard count > 0 else {
            return 0
        }
        let size = CGFloat(count) * GMMergeViewTokens.actionSize + CGFloat(count - 1) * GMMergeViewTokens.actionsGap
        return max(GMMergeViewTokens.actionsWidth, isUsed ? size + 2 * GMMergeViewTokens.actionsPaddingX : 0)
    }

    var gutter: CGFloat { numbersWidth + buttonsWidth }

    /// Each side's numbers face the result: the left pane has them on its right.
    var isGutterLast: Bool { pane == .left }

    /// The top of a row, from the top of the content.
    func top(_ row: Int) -> CGFloat { Self.paddingY + CGFloat(row) * line.height }

    var contentHeight: CGFloat { CGFloat(lines) * line.height + 2 * Self.paddingY }

    /// The rows between two heights of the content.
    func rows(from top: CGFloat, to bottom: CGFloat) -> Range<Int> {
        let first = Int(((top - Self.paddingY) / line.height).rounded(.down))
        let last = Int(((bottom - Self.paddingY) / line.height).rounded(.up))
        let start = min(max(0, first), lines)
        return start..<max(start, min(last, lines))
    }

    /// A button's box, from the gutter's left edge and the content's top.
    func box(_ button: Button) -> CGRect {
        let size = GMMergeViewTokens.actionSize
        let column = isGutterLast ? 0 : numbersWidth
        let left = column + GMMergeViewTokens.actionsPaddingX
            + CGFloat(button.place) * (size + GMMergeViewTokens.actionsGap)
        return CGRect(x: left, y: top(button.row) + (line.height - size) / 2, width: size, height: size)
    }

    func title(_ button: Button) -> String {
        "\(button.action == .ignore ? "Ignore" : "Apply") \(pane.rawValue) change"
    }

    // MARK: Drawing

    /// The chunks' colors on the rows, between two sides, with the content's top at `top`.
    func drawTints(
        _ rows: Range<Int>, from start: CGFloat, to end: CGFloat, top: CGFloat, palette: Palette, scale: CGFloat,
        in cg: CGContext
    ) {
        let left = (start * scale).rounded() / scale
        let width = (end * scale).rounded() / scale - left
        for tint in tints where tint.lines.overlaps(rows) {
            let height = CGFloat(tint.lines.count) * line.height
            let box = CGRect(x: left, y: top + self.top(tint.lines.lowerBound), width: width, height: height)
                .onPixels(scale)
            cg.setFillColor(palette.cgColor(tint.kind.fill))
            cg.fill(box)
            cg.setFillColor(palette.cgColor(tint.kind.edge))
            cg.fill(CGRect(x: left, y: box.minY, width: width, height: Self.edge))
            if tint.isClosed {
                cg.fill(CGRect(x: left, y: box.maxY - Self.edge, width: width, height: Self.edge))
            }
        }
    }

    /// The gutter from `left`, as high as the pane: the chunks' colors and the numbers, without the buttons.
    func drawGutter(
        _ rows: Range<Int>, left: CGFloat, top: CGFloat, height: CGFloat, palette: Palette, scale: CGFloat,
        in cg: CGContext
    ) {
        let start = (left * scale).rounded() / scale
        let end = ((left + gutter) * scale).rounded() / scale
        cg.setFillColor(palette.cgColor(.editorGutter))
        cg.fill(CGRect(x: start, y: 0, width: end - start, height: height))
        drawTints(rows, from: left, to: left + gutter, top: top, palette: palette, scale: scale, in: cg)
        let right = left + (isGutterLast ? gutter : numbersWidth)
        let color = palette.cgColor(.editorLineNumber)
        for row in rows {
            NCodeEditorLook.drawNumber(
                row + 1, right: right, top: top + self.top(row), color: color, line: line, scale: scale, in: cg)
        }
    }

    /// A chunk's button in `frame`. `lit` is under the pointer or with the keyboard's focus.
    static func draw(
        _ button: Button, in frame: CGRect, lit: Bool, palette: Palette, scale: CGFloat, on cg: CGContext
    ) {
        // WebKit paints boxes and SVGs on whole device pixels.
        let pixel = { (value: CGFloat) in (value * scale).rounded() / scale }
        if lit {
            let box = CGRect(x: pixel(frame.minX), y: pixel(frame.minY), width: frame.width, height: frame.height)
            let radius = GMRadius.small
            cg.addPath(CGPath(roundedRect: box, cornerWidth: radius, cornerHeight: radius, transform: nil))
            cg.setFillColor(palette.cgColor(.hover))
            cg.fillPath()
        }
        let color = palette.cgColor(NMergeConnectorLook.ink(button.action, kind: button.kind, lit: lit))
        let points = GMMergeViewTokens.actionIcon
        let key = NIconImages.Key(
            name: icon(button), points: points, lineWidth: NIconStroke.bold.width, scale: scale, color: color)
        guard let image = NIconImages.image(key, color: color) else {
            return
        }
        cg.saveGState()
        // A bitmap's y runs up, the canvas's down.
        cg.translateBy(x: pixel(frame.midX - points / 2), y: pixel(frame.midY - points / 2) + points)
        cg.scaleBy(x: 1, y: -1)
        cg.draw(image, in: CGRect(x: 0, y: 0, width: points, height: points))
        cg.restoreGState()
    }

    private static func icon(_ button: Button) -> GMIconName {
        switch button.action {
        case .apply: button.pointsRight ? .chevronsRight : .chevronsLeft
        case .ignore: .x
        case .revert: .discard
        }
    }
}
