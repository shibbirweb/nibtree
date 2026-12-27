import NibtreeTokens
import SwiftUI

/// Everything a patch view draws, worked out once from its props as PatchView.svelte's styles do.
struct NPatchViewLook: Sendable {
    /// One line on screen.
    struct Row: Sendable {
        let kind: NPatchLine.Kind
        let text: String
        /// The width of its text and the padding beside it, which its tint covers even past the box's edge.
        let width: CGFloat
    }

    /// The rows of one canvas or one selectable text: a drawing much taller than this has no room in a layer.
    static let chunk = 200
    /// CSS's own `tab-size`.
    private static let tabSize = 8

    let rows: [Row]
    /// The widest row's width.
    let width: CGFloat
    let font = NTypography.FontKey(GMTextStyles.code, size: GMFontSize.code)
    let headerFont = NTypography.FontKey(GMTextStyles.code, size: GMFontSize.code, weight: .semibold)
    let line: NLineBox
    let headerLine: NLineBox
    let state = NPatchViewState()

    @MainActor
    init(lines: [NPatchLine], note: String) {
        var rows: [Row] = []
        rows.reserveCapacity(lines.count + 1)
        for line in lines {
            rows.append(contentsOf: Self.rows(line, font: line.kind == .file ? headerFont : font))
        }
        // The web's template has a line break between the lines and the note, which `white-space: pre` gives a line.
        rows.append(Row(kind: .context, text: "", width: 0))
        if !note.isEmpty {
            rows.append(contentsOf: Self.rows(NPatchLine(.hunk, note), font: font))
        }
        self.rows = rows
        width = rows.map(\.width).max() ?? 0
        let lineHeight = Double(GMPatchViewTokens.lineHeight)
        line = NTextMetrics.lineBox(font, lineHeight: lineHeight)
        headerLine = NTextMetrics.lineBox(headerFont, lineHeight: lineHeight)
    }

    /// A patch line's rows: one, unless its text has newlines of its own, whose rows are all as wide as the widest.
    @MainActor
    private static func rows(_ line: NPatchLine, font: NTypography.FontKey) -> [Row] {
        let split = NCodeLines.split(line.text, tabSize: tabSize)
        let texts = split.isEmpty ? [""] : split
        let widest = texts.map { textWidth($0, font: font) }.max() ?? 0
        return texts.map { Row(kind: line.kind, text: $0, width: widest + 2 * GMPatchViewTokens.linePaddingX) }
    }

    /// Every character of the code font is as wide, so only a text with others has to be measured. A patch does not
    /// follow the size of the editors.
    @MainActor
    private static func textWidth(_ text: String, font: NTypography.FontKey) -> CGFloat {
        let units = text.utf8.count
        return units == text.utf16.count
            ? CGFloat(units) * NTextMetrics.width(of: "0", font: font, kerning: 0) : words(text, font: font).width
    }

    @MainActor
    private static func words(_ text: String, font: NTypography.FontKey) -> NTextEngine.Layout {
        NTextEngine.layout(text, font: font, kerning: 0, tabular: false, truncate: false, width: nil)
    }

    /// The whole patch as one text, for VoiceOver.
    var spoken: String { rows.map(\.text).joined(separator: "\n").trimmingCharacters(in: .newlines) }

    // MARK: Sizes

    /// All of the rows with the padding above and below them.
    var pageHeight: CGFloat { height(0..<rows.count) + 2 * GMPatchViewTokens.paddingY }

    func height(_ range: Range<Int>) -> CGFloat { CGFloat(range.count) * line.height }

    /// The box for the room on offer, which it fills (`flex: 1`), or for its rows where none is given.
    func boxSize(width: CGFloat?, height: CGFloat?) -> CGSize {
        CGSize(width: width ?? self.width, height: height ?? pageHeight)
    }

    /// Whether the rows are too tall or too wide for a box of `size`.
    func overflows(_ size: CGSize) -> Bool {
        pageHeight > size.height + 0.01 || width > size.width + 0.01
    }

    /// The rows by canvas.
    var chunks: [Range<Int>] {
        stride(from: 0, to: rows.count, by: Self.chunk).map { $0..<min($0 + Self.chunk, rows.count) }
    }

    // MARK: Drawing

    /// The rows' tints, across a box `width` points wide, and their texts when `words` is set. `top` is the first
    /// row's top, fractions kept, in a canvas that sits on whole device pixels.
    @MainActor
    func draw(
        _ range: Range<Int>, width: CGFloat, left: CGFloat = 0, top: CGFloat, words: Bool, palette: Palette,
        scale: CGFloat, in cg: CGContext
    ) {
        for (index, row) in rows[range].enumerated() {
            let y = top + CGFloat(index) * line.height
            if let tint = row.kind.tint {
                // WebKit puts a background's edges on whole device pixels.
                let from = (y * scale).rounded() / scale
                let to = ((y + line.height) * scale).rounded() / scale
                cg.setFillColor(palette.cgColor(tint))
                cg.fill(CGRect(x: 0, y: from, width: max(width, row.width), height: to - from))
            }
            guard words, !row.text.isEmpty else {
                continue
            }
            let header = row.kind == .file
            cg.saveGState()
            cg.translateBy(x: left + GMPatchViewTokens.linePaddingX, y: y)
            NTextEngine.draw(
                Self.words(row.text, font: header ? headerFont : font), line: header ? headerLine : line,
                color: palette.cgColor(row.kind.ink), strike: nil, scale: scale, in: cg, phase: y)
            cg.restoreGState()
        }
    }

    /// The rows as SwiftUI's own text, which can be selected.
    @MainActor
    func text(_ range: Range<Int>, palette: Palette) -> AttributedString {
        var text = AttributedString()
        for (index, row) in rows[range].enumerated() {
            var part = AttributedString(index == 0 ? row.text : "\n" + row.text)
            part.swiftUI.font = NTypography.font(row.kind == .file ? headerFont : font)
            part.swiftUI.foregroundColor = palette.color(row.kind.ink)
            text.append(part)
        }
        return text
    }
}

/// Where a patch view's box was placed, fractions kept.
final class NPatchViewState: @unchecked Sendable {
    var origin = CGPoint.zero
}

extension NPatchLine.Kind {
    /// The color behind the line, nil for the box's own.
    var tint: GMColorToken? {
        switch self {
        case .hunk: .panelAlt
        case .added: .diffAdded
        case .deleted: .diffDeleted
        case .file, .context: nil
        }
    }

    var ink: GMColorToken {
        switch self {
        case .file: .textDim
        case .hunk: .accent
        case .added, .deleted, .context: .text
        }
    }
}
