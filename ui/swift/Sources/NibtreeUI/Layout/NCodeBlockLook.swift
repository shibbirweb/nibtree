import NibtreeTokens
import SwiftUI

/// Everything a code block draws, worked out once from its props as CodeBlock.svelte's classes do.
struct NCodeBlockLook: Sendable {
    /// CodeBlock.svelte's `1px solid` border around a command or a preview.
    nonisolated static let cssBorder: CGFloat = 1

    let variant: NCodeBlock.Variant
    let lines: [String]
    let font: NTypography.FontKey
    let line: NLineBox
    /// The height the box stops growing at, padding and border included; nil for none.
    let cap: CGFloat?
    let state = NCodeBlockState()

    @MainActor
    init(text: String, variant: NCodeBlock.Variant, maxHeight: NCodeHeight) {
        self.variant = variant
        // A preview's `tab-size: 4`; CSS's own is 8.
        lines = NCodeLines.split(text, tabSize: variant == .preview ? 4 : 8)
        let small = variant == .output || variant == .value
        font = NTypography.FontKey(GMTextStyles.code, size: small ? GMFontSize.small : GMFontSize.compact)
        let lineHeight: Double? =
            switch variant {
            case .output: Double(GMCodeBlockTokens.lineHeight / font.size)
            case .preview: GMLineHeight.normal
            case .command, .detail, .prompt, .value: nil
            }
        line = NTextMetrics.lineBox(font, lineHeight: lineHeight)
        cap = maxHeight.points ?? (variant == .prompt ? GMCodeBlockTokens.promptMaxHeight : nil)
    }

    /// `white-space: pre-wrap`; an output's and a preview's lines stay whole (`pre`).
    var wraps: Bool { variant != .output && variant != .preview }

    /// The ways the text can be too big for its box.
    var axes: Axis.Set {
        if wraps {
            return .vertical
        }
        return cap == nil ? .horizontal : [.horizontal, .vertical]
    }

    var border: EdgeInsets {
        switch variant {
        case .output:
            EdgeInsets(top: 0, leading: GMBorderWidth.thick, bottom: 0, trailing: 0)
        case .command, .preview:
            Self.insets(x: Self.cssBorder, y: Self.cssBorder)
        case .detail, .prompt, .value:
            EdgeInsets()
        }
    }

    var padding: EdgeInsets {
        switch variant {
        case .output, .command: Self.insets(x: GMCodeBlockTokens.paddingX, y: GMCodeBlockTokens.paddingY)
        case .preview: Self.insets(x: GMCodeBlockTokens.previewPaddingX, y: GMCodeBlockTokens.previewPaddingY)
        case .prompt: Self.insets(x: GMCodeBlockTokens.promptPadding, y: GMCodeBlockTokens.promptPadding)
        case .value: Self.insets(x: GMCodeBlockTokens.valuePaddingX, y: GMCodeBlockTokens.valuePaddingY)
        case .detail: EdgeInsets()
        }
    }

    private static func insets(x: CGFloat, y: CGFloat) -> EdgeInsets {
        EdgeInsets(top: y, leading: x, bottom: y, trailing: x)
    }

    var radius: CGFloat {
        switch variant {
        case .command: GMCodeBlockTokens.radius
        case .preview, .prompt: GMRadius.control
        case .value: GMCodeBlockTokens.valueRadius
        case .output, .detail: 0
        }
    }

    var fill: GMColorToken? {
        switch variant {
        case .preview: .editorBg
        case .detail: nil
        case .output, .command, .prompt, .value: .panelAlt
        }
    }

    var tone: GMColorToken {
        variant == .command || variant == .detail ? .textDim : .text
    }

    /// The text's lines in `room` points (nil: as wide as it likes), kept for the last room asked for.
    @MainActor
    func words(room: CGFloat?) -> NTextEngine.Layout {
        let room = wraps ? room.map { max(1, $0) } : nil
        if let known = state.words, known.room == room {
            return known.layout
        }
        let layouts = lines.map {
            NTextEngine.layout($0, font: font, kerning: 0, tabular: false, truncate: false, width: room)
        }
        let layout = NTextEngine.Layout(lines: layouts.flatMap(\.lines), width: layouts.map(\.width).max() ?? 0)
        state.words = (room, layout)
        return layout
    }

    /// The text and its padding, all of it, in a box `width` points wide inside its border (nil: the text's own).
    @MainActor
    func pageSize(width: CGFloat?) -> CGSize {
        let padding = padding
        let sides = padding.leading + padding.trailing
        let words = words(room: width.map { $0 - sides })
        return CGSize(
            width: words.width + sides,
            height: CGFloat(words.lines.count) * line.height + padding.top + padding.bottom)
    }

    /// The box for the width on offer, which it fills like a CSS block, or for its text's own width.
    @MainActor
    func boxSize(width: CGFloat?) -> CGSize {
        let border = border
        let sides = border.leading + border.trailing
        let page = pageSize(width: width.map { $0 - sides })
        let height = page.height + border.top + border.bottom
        return CGSize(width: width ?? page.width + sides, height: min(height, cap ?? height))
    }

    /// Whether the text is too tall, or a whole line too wide, for a box of `size`.
    @MainActor
    func overflows(_ size: CGSize) -> Bool {
        let border = border
        let inside = CGSize(
            width: size.width - border.leading - border.trailing, height: size.height - border.top - border.bottom)
        let page = pageSize(width: inside.width)
        return page.height > inside.height + 0.01 || (!wraps && page.width > inside.width + 0.01)
    }

    @MainActor
    func drawBox(size: CGSize, palette: Palette, in cg: CGContext) {
        guard let fill else {
            return
        }
        let box = CGRect(origin: .zero, size: size)
        if variant == .output {
            cg.setFillColor(palette.cgColor(fill))
            cg.fill(box)
            cg.setFillColor(palette.cgColor(.borderStrong))
            cg.fill(CGRect(x: 0, y: 0, width: GMBorderWidth.thick, height: size.height))
            return
        }
        let corner = min(radius, size.width / 2, size.height / 2)
        let outer = CGPath(roundedRect: box, cornerWidth: corner, cornerHeight: corner, transform: nil)
        cg.addPath(outer)
        cg.setFillColor(palette.cgColor(fill))
        cg.fillPath()
        let inside = box.insetBy(dx: Self.cssBorder, dy: Self.cssBorder)
        guard border.top > 0, inside.width > 0, inside.height > 0 else {
            return
        }
        let inner = max(0, corner - Self.cssBorder)
        cg.addPath(outer)
        cg.addPath(CGPath(roundedRect: inside, cornerWidth: inner, cornerHeight: inner, transform: nil))
        cg.setFillColor(palette.cgColor(.border))
        cg.fillPath(using: .evenOdd)
    }

    /// The text in the box's own canvas. SwiftUI put the canvas on whole device pixels; the words keep the fractions
    /// WebKit draws at.
    @MainActor
    func drawWords(size: CGSize, palette: Palette, scale: CGFloat, in cg: CGContext) {
        let (border, padding, origin) = (border, padding, state.origin)
        let left = origin.x - (origin.x * scale).rounded() / scale + border.leading + padding.leading
        let top = origin.y - (origin.y * scale).rounded() / scale + border.top + padding.top
        cg.saveGState()
        // Text that does not fit is cut at the border until the scroll view takes over.
        cg.clip(
            to: CGRect(
                x: border.leading, y: border.top, width: max(0, size.width - border.leading - border.trailing),
                height: max(0, size.height - border.top - border.bottom)))
        cg.translateBy(x: left, y: top)
        NTextEngine.draw(
            words(room: state.room), line: line, color: palette.cgColor(tone), strike: nil, scale: scale, in: cg,
            phase: top)
        cg.restoreGState()
    }
}

/// What a code block's layout hands its drawing and its scrolled page.
final class NCodeBlockState: @unchecked Sendable {
    /// Where the box was placed, fractions kept.
    var origin = CGPoint.zero
    /// The box inside its border.
    var viewport = CGSize.zero
    /// The width the text may use.
    var room: CGFloat?
    var words: (room: CGFloat?, layout: NTextEngine.Layout)?
}
