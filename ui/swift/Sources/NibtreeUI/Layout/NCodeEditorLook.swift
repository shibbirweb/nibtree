import NibtreeCode
import NibtreeTokens
import SwiftUI

/// Everything a code editor draws at rest, worked out from its props as CodeEditor.svelte and `editor/theme.ts` do.
/// The live editor (`NCodeEditorView`) takes its sizes from here too.
@MainActor
struct NCodeEditorLook {
    /// CodeMirror's room above and below the code and beside a line's text.
    nonisolated static let paddingY = NCodeViewLook.paddingY
    nonisolated static let codeLeft = NCodeViewLook.codeLeft
    nonisolated static let codeRight = NCodeViewLook.codeRight
    /// `--code-line-height`, which only the app's settings change.
    nonisolated static let lineHeight = 1.25
    /// The app's `editorCursorWidth` and half of `BLINK_MS`, until its settings change them.
    nonisolated static let caretWidth: CGFloat = 2
    nonisolated static let blink: TimeInterval = 0.6
    /// CodeMirror's own colors of a bracket and its other side, and of one without (its base theme), light and dark.
    nonisolated static let matchingBracket = CGColor(
        srgbRed: 0x32 / 255, green: 0x8c / 255, blue: 0x82 / 255, alpha: 0x52 / 255)
    nonisolated static let strayBracket = CGColor(
        srgbRed: 0xbb / 255, green: 0x55 / 255, blue: 0x55 / 255, alpha: 0x44 / 255)
    static let numberFont = NTypography.FontKey(GMTextStyles.code, size: GMFontSize.code)

    /// The height of a letter's background in CSS, which is less than the line's.
    static var letterHeight: CGFloat {
        let font = NTypography.nsFont(numberFont)
        return font.ascender.rounded() + (-font.descender).rounded()
    }

    static var line: NLineBox { NTextMetrics.lineBox(numberFont, lineHeight: lineHeight) }

    let page: NCodePage
    let numbered: Bool
    let wraps: Bool
    let line: NLineBox
    /// The line numbers' column, 0 without them.
    let gutter: CGFloat
    let state = NCodeEditorState()

    init(value: String, language: NCodeLanguage, lineNumbers: Bool, wrap: Bool) {
        page = NCodePage.shared(value, language: language)
        numbered = lineNumbers
        wraps = wrap
        line = Self.line
        gutter = lineNumbers ? Self.gutter(lines: page.rows.count) : 0
    }

    /// Room for the widest number of as many digits, 99 for 12 lines.
    static func gutter(lines: Int) -> CGFloat {
        let digits = CGFloat(String(max(1, lines)).count)
        let padding = GMCodeEditorTokens.gutterPaddingLeft + GMCodeEditorTokens.gutterPaddingRight
        return max(GMCodeEditorTokens.gutterMinWidth, digits * NCodePage.advance + padding)
    }

    /// The width of the editor that shows its longest line.
    var naturalWidth: CGFloat { gutter + Self.codeLeft + page.width + Self.codeRight }

    /// The rows of each line in an editor `width` wide, by its units; nil when lines do not wrap.
    func rows(width: CGFloat) -> [[Range<Int>]]? {
        guard wraps else {
            return nil
        }
        if let known = state.rows, known.width == width {
            return known.rows
        }
        let room = max(0, width - gutter - Self.codeLeft - Self.codeRight)
        let rows = page.rows.indices.map { index -> [Range<Int>] in
            let (units, offsets) = page.measure(index)
            return NCodeWrap.rows(units, offsets: offsets, width: room)
        }
        state.rows = (width, rows)
        return rows
    }

    /// All of the code with its padding.
    func contentHeight(width: CGFloat) -> CGFloat {
        let count = rows(width: width)?.reduce(0) { $0 + $1.count } ?? page.rows.count
        return CGFloat(count) * line.height + 2 * Self.paddingY
    }

    /// Whether the code is too tall or too wide for an editor of `size`.
    func overflows(_ size: CGSize) -> Bool {
        contentHeight(width: size.width) > size.height + 0.01 || (!wraps && naturalWidth > size.width + 0.01)
    }

    // MARK: Drawing

    /// SwiftUI put the canvas on whole device pixels; the words keep the fractions WebKit draws at, and the
    /// backgrounds end on whole pixels.
    func draw(size: CGSize, palette: Palette, scale: CGFloat, in cg: CGContext) {
        let origin = state.origin
        let left = origin.x - (origin.x * scale).rounded() / scale
        let top = origin.y - (origin.y * scale).rounded() / scale + Self.paddingY
        func snap(_ value: CGFloat) -> CGFloat { (value * scale).rounded() / scale }

        cg.setFillColor(palette.cgColor(.editorBg))
        cg.fill(CGRect(origin: .zero, size: size))
        if numbered {
            cg.setFillColor(palette.cgColor(.editorGutter))
            cg.fill(CGRect(x: 0, y: 0, width: snap(left + gutter), height: size.height))
        }
        let rows = rows(width: size.width)
        // The caret is at the start until the editor is used.
        let activeRows = CGFloat(rows?.first?.count ?? 1)
        cg.setFillColor(palette.cgColor(.editorActiveLine))
        cg.fill(CGRect(x: 0, y: top, width: size.width, height: activeRows * line.height).onPixels(scale))

        cg.saveGState()
        // Code that does not fit is cut until the live editor scrolls it.
        cg.clip(to: CGRect(origin: .zero, size: size))
        var y = top
        for index in page.rows.indices where y < size.height {
            if numbered {
                let color = palette.cgColor(index == 0 ? .textDim : .editorLineNumber)
                Self.drawNumber(
                    index + 1, right: left + gutter, top: y, color: color, line: line, scale: scale, in: cg)
            }
            for part in rows?[index] ?? [0..<Int.max] {
                let baseline = snap(y + line.baseline)
                let x = left + gutter + Self.codeLeft
                if wraps {
                    page.draw(index, part: part, x: x, baseline: baseline, palette: palette, in: cg)
                } else {
                    page.draw(index, x: x, baseline: baseline, palette: palette, in: cg)
                }
                y += line.height
            }
        }
        cg.restoreGState()
    }

    /// A line number in a column that ends at `right`.
    static func drawNumber(
        _ number: Int, right: CGFloat, top: CGFloat, color: CGColor, line: NLineBox, scale: CGFloat, in cg: CGContext
    ) {
        let words = NTextEngine.layout(
            String(number), font: numberFont, kerning: 0, tabular: false, truncate: false, width: nil)
        cg.saveGState()
        cg.translateBy(x: right - GMCodeEditorTokens.gutterPaddingRight - words.width, y: top)
        NTextEngine.draw(words, line: line, color: color, strike: nil, scale: scale, in: cg, phase: top)
        cg.restoreGState()
    }
}

/// Where a resting editor was placed, fractions kept, and its rows for its last width.
@MainActor
final class NCodeEditorState {
    var origin = CGPoint.zero
    var rows: (width: CGFloat, rows: [[Range<Int>]])?
}

extension CGRect {
    /// Its top and its bottom on whole device pixels, where WebKit ends a background.
    func onPixels(_ scale: CGFloat) -> CGRect {
        let top = (minY * scale).rounded() / scale
        return CGRect(x: minX, y: top, width: width, height: (maxY * scale).rounded() / scale - top)
    }
}
