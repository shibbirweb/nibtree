import NibtreeTokens
import SwiftUI

/// Everything a code view draws at rest, worked out once from its props as CodeView.svelte's styles do.
struct NCodeViewLook: Sendable {
    /// CodeView.svelte's `1px solid` border.
    static let cssBorder: CGFloat = 1
    static let innerRadius = GMRadius.menu - cssBorder
    /// CodeMirror's own sizes (its base theme): the room above and below the code, beside a line's text, and beside a
    /// line number, whose column is never thinner than 20 points.
    static let paddingY: CGFloat = 4
    static let codeLeft: CGFloat = 6
    static let codeRight: CGFloat = 2
    static let numberLeft: CGFloat = 5
    static let numberRight: CGFloat = 3
    static let numberMinWidth: CGFloat = 20
    /// The lines of one canvas or one selectable text: a drawing much taller than this has no room in a layer.
    static let chunk = 200

    let page: NCodePage
    let numbered: Bool
    /// The height the code stops growing at, inside the border; nil for none.
    let cap: CGFloat?
    let numberFont: NTypography.FontKey
    let line: NLineBox
    /// The line numbers' column, 0 without them.
    let gutter: CGFloat
    let state = NCodeViewState()

    @MainActor
    init(source: String, language: NCodeView.Language, lineNumbers: Bool, maxHeight: NCodeHeight) {
        page = NCodePage.shared(source, language: language.code, in: .view)
        numbered = lineNumbers
        numberFont = NTypography.FontKey(GMTextStyles.code, size: NCodeFont.current.size)
        cap = maxHeight.points
        line = NTextMetrics.lineBox(numberFont, lineHeight: GMLineHeight.relaxed)
        // CodeMirror leaves room for the widest number of as many digits, 99 for 12 lines.
        let digits = CGFloat(String(page.rows.count).count)
        gutter = lineNumbers
            ? max(Self.numberMinWidth, digits * NCodePage.advance + Self.numberLeft + Self.numberRight) : 0
    }

    /// All of the code with its padding.
    var pageSize: CGSize {
        CGSize(
            width: gutter + Self.codeLeft + page.width + Self.codeRight,
            height: CGFloat(page.rows.count) * line.height + 2 * Self.paddingY)
    }

    /// The box for the width on offer, which it fills like a CSS block, or for its longest line.
    func boxSize(width: CGFloat?) -> CGSize {
        let page = pageSize
        return CGSize(
            width: width ?? page.width + 2 * Self.cssBorder,
            height: min(page.height, cap ?? page.height) + 2 * Self.cssBorder)
    }

    /// Whether the code is too tall or too wide for a box of `size`.
    func overflows(_ size: CGSize) -> Bool {
        let page = pageSize
        return page.height > size.height - 2 * Self.cssBorder + 0.01
            || page.width > size.width - 2 * Self.cssBorder + 0.01
    }

    var axes: Axis.Set { cap == nil ? .horizontal : [.horizontal, .vertical] }

    /// The lines by canvas.
    var chunks: [Range<Int>] {
        stride(from: 0, to: page.rows.count, by: Self.chunk).map { $0..<min($0 + Self.chunk, page.rows.count) }
    }

    /// The room above a chunk's first line, inside its own height.
    func top(_ chunk: Range<Int>) -> CGFloat { chunk.lowerBound == 0 ? Self.paddingY : 0 }

    func height(_ chunk: Range<Int>) -> CGFloat {
        let bottom = chunk.upperBound == page.rows.count ? Self.paddingY : 0
        return top(chunk) + CGFloat(chunk.count) * line.height + bottom
    }

    // MARK: Drawing

    @MainActor
    func drawBox(size: CGSize, palette: Palette, scale: CGFloat, in cg: CGContext) {
        let box = CGRect(origin: .zero, size: size)
        let radius = min(GMRadius.menu, size.width / 2, size.height / 2)
        let outer = CGPath(roundedRect: box, cornerWidth: radius, cornerHeight: radius, transform: nil)
        cg.addPath(outer)
        cg.setFillColor(palette.cgColor(.editorBg))
        cg.fillPath()
        let inside = box.insetBy(dx: Self.cssBorder, dy: Self.cssBorder)
        guard inside.width > 0, inside.height > 0 else {
            return
        }
        let corner = max(0, radius - Self.cssBorder)
        let inner = CGPath(roundedRect: inside, cornerWidth: corner, cornerHeight: corner, transform: nil)
        if numbered {
            cg.saveGState()
            cg.addPath(inner)
            cg.clip()
            cg.setFillColor(palette.cgColor(.editorGutter))
            // WebKit ends a background on a whole device pixel.
            let right = ((inside.minX + gutter) * scale).rounded() / scale
            cg.fill(CGRect(x: inside.minX, y: inside.minY, width: right - inside.minX, height: inside.height))
            cg.restoreGState()
        }
        cg.addPath(outer)
        cg.addPath(inner)
        cg.setFillColor(palette.cgColor(.borderStrong))
        cg.fillPath(using: .evenOdd)
    }

    /// The numbers and the code in the box's own canvas. SwiftUI put the canvas on whole device pixels; the words keep
    /// the fractions WebKit draws at.
    @MainActor
    func drawWords(size: CGSize, palette: Palette, scale: CGFloat, in cg: CGContext) {
        let origin = state.origin
        let left = origin.x - (origin.x * scale).rounded() / scale + Self.cssBorder
        let top = origin.y - (origin.y * scale).rounded() / scale + Self.cssBorder + Self.paddingY
        let rows = 0..<page.rows.count
        cg.saveGState()
        // Code that does not fit is cut at the border until the scroll view takes over.
        cg.clip(to: CGRect(origin: .zero, size: size).insetBy(dx: Self.cssBorder, dy: Self.cssBorder))
        drawNumbers(rows, left: left, top: top, palette: palette, scale: scale, in: cg)
        drawCode(rows, left: left + gutter + Self.codeLeft, top: top, palette: palette, scale: scale, in: cg)
        cg.restoreGState()
    }

    @MainActor
    func drawCode(
        _ rows: Range<Int>, left: CGFloat, top: CGFloat, palette: Palette, scale: CGFloat, in cg: CGContext
    ) {
        for (index, row) in rows.enumerated() {
            let baseline = top + CGFloat(index) * line.height + line.baseline
            page.draw(row, x: left, baseline: (baseline * scale).rounded() / scale, palette: palette, in: cg)
        }
    }

    @MainActor
    func drawNumbers(
        _ rows: Range<Int>, left: CGFloat, top: CGFloat, palette: Palette, scale: CGFloat, in cg: CGContext
    ) {
        guard numbered else {
            return
        }
        let color = palette.cgColor(.editorLineNumber)
        for (index, row) in rows.enumerated() {
            let number = NTextEngine.layout(
                String(row + 1), font: numberFont, kerning: 0, tabular: false, truncate: false, width: nil)
            let y = top + CGFloat(index) * line.height
            cg.saveGState()
            cg.translateBy(x: left + gutter - Self.numberRight - number.width, y: y)
            NTextEngine.draw(number, line: line, color: color, strike: nil, scale: scale, in: cg, phase: y)
            cg.restoreGState()
        }
    }
}

/// Where a code view's box was placed, fractions kept.
final class NCodeViewState: @unchecked Sendable {
    var origin = CGPoint.zero
}
