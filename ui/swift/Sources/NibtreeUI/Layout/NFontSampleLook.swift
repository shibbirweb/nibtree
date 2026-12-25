import AppKit
import NibtreeTokens
import SwiftUI

/// Everything a font sample draws, worked out once from its props as FontSample.svelte's styles do, and shared by
/// samples with the same props. Core Text lines never change once made, so sharing is safe.
final class NFontSampleLook: @unchecked Sendable {
    struct Key: Hashable, Sendable {
        var lines: [NSampleLine]
        var variant = NFontSample.Variant.editor
        var fontFamily: String?
        var fontSize = Double(GMFontSize.ui)
        var fontWeight = 400
        var boldWeight = 700
        var letterSpacing = 0.0
        var lineHeight = 1.0
        var ligatures = true
    }

    /// Marks the dim runs in a line's string.
    nonisolated static let dimKey = NSAttributedString.Key("NibtreeSampleDim")
    /// FontSample.svelte's `1px solid` border.
    nonisolated static let cssBorder: CGFloat = 1

    /// Emptied when it grows past `limit`: a slider in Settings makes a new look at every step.
    @MainActor private static var looks: [Key: NFontSampleLook] = [:]
    private static let limit = 64

    /// The fonts changed.
    @MainActor
    static func forget() {
        looks = [:]
    }

    let lines: [CTLine]
    let lineHeight: CGFloat
    /// The baseline from a line's top.
    let baseline: CGFloat
    /// The box when nothing limits its width: the widest line, the padding and the border.
    let size: CGSize

    var innerSize: CGSize {
        CGSize(width: size.width - 2 * Self.cssBorder, height: size.height - 2 * Self.cssBorder)
    }

    @MainActor
    static func shared(_ key: Key) -> NFontSampleLook {
        if let look = looks[key] {
            return look
        }
        if looks.count >= limit {
            looks.removeAll(keepingCapacity: true)
        }
        let look = NFontSampleLook(key)
        looks[key] = look
        return look
    }

    @MainActor
    init(_ key: Key) {
        let size = CGFloat(key.fontSize)
        let font = NSampleFont.font(
            family: key.fontFamily, size: size, weight: key.fontWeight, ligatures: key.ligatures)
        let bold = NSampleFont.font(
            family: key.fontFamily, size: size, weight: key.boldWeight, ligatures: key.ligatures)
        lines = key.lines.map { Self.line($0, font: font, bold: bold, letterSpacing: key.letterSpacing) }
        // WebKit's line boxes, as in `NTextMetrics`: the normal height is the rounded ascent, descent and line gap.
        let (ascent, descent) = (font.ascender, -font.descender)
        let normal = ascent.rounded() + descent.rounded() + font.leading.rounded()
        let snap = { (value: CGFloat) in (value * 64).rounded(.down) / 64 }
        let height = snap(
            key.variant == .editor ? CGFloat(GMLineHeight.sample) * size : CGFloat(key.lineHeight) * normal)
        lineHeight = height
        baseline = snap((height - ascent - descent) / 2 + ascent)
        let widest = lines.map { CGFloat(CTLineGetTypographicBounds($0, nil, nil, nil)) }.max() ?? 0
        self.size = CGSize(
            width: widest + 2 * (GMFontSampleTokens.paddingX + Self.cssBorder),
            height: CGFloat(lines.count) * height + 2 * (GMFontSampleTokens.paddingY + Self.cssBorder))
    }

    @MainActor
    private static func line(_ line: NSampleLine, font: NSFont, bold: NSFont, letterSpacing: Double) -> CTLine {
        let built = NSMutableAttributedString()
        for part in line.parts + [NSamplePart(line.text)] where !part.text.isEmpty {
            let run = NSMutableAttributedString(
                attributedString: NTextEngine.attributed(
                    part.text, font: part.bold ? bold : font, kerning: letterSpacing, tabular: false))
            if line.dim || part.dim {
                run.addAttribute(dimKey, value: true, range: NSRange(location: 0, length: run.length))
            }
            built.append(run)
        }
        return CTLineCreateWithAttributedString(built)
    }

    @MainActor
    func drawBox(size: CGSize, palette: Palette, in cg: CGContext) {
        let box = CGRect(origin: .zero, size: size)
        let radius = min(GMRadius.control, size.width / 2, size.height / 2)
        let outer = CGPath(roundedRect: box, cornerWidth: radius, cornerHeight: radius, transform: nil)
        cg.addPath(outer)
        cg.setFillColor(palette.cgColor(.editorBg))
        cg.fillPath()
        let inside = box.insetBy(dx: Self.cssBorder, dy: Self.cssBorder)
        guard inside.width > 0, inside.height > 0 else {
            return
        }
        let inner = max(0, radius - Self.cssBorder)
        cg.addPath(outer)
        cg.addPath(CGPath(roundedRect: inside, cornerWidth: inner, cornerHeight: inner, transform: nil))
        cg.setFillColor(palette.cgColor(.borderStrong))
        cg.fillPath(using: .evenOdd)
    }

    /// The lines inside the padding. `origin` is where the box was placed, border included: SwiftUI put the canvas on
    /// whole device pixels, and the words keep the fractions WebKit draws at. Nil draws them for a scroll view, whose
    /// canvas starts inside the border.
    @MainActor
    func drawWords(at origin: CGPoint?, palette: Palette, scale: CGFloat, in cg: CGContext) {
        let border = origin == nil ? 0 : Self.cssBorder
        let spot = origin ?? .zero
        let left = spot.x - (spot.x * scale).rounded() / scale + border + GMFontSampleTokens.paddingX
        let top = spot.y - (spot.y * scale).rounded() / scale + border + GMFontSampleTokens.paddingY
        let (text, dim) = (palette.cgColor(.text), palette.cgColor(.textDim))
        cg.setShouldSmoothFonts(false)
        cg.textMatrix = .identity
        for (index, line) in lines.enumerated() {
            // Baselines sit on whole device pixels, as in WebKit.
            let exact = top + CGFloat(index) * lineHeight + baseline
            cg.saveGState()
            cg.translateBy(x: left, y: (exact * scale).rounded() / scale)
            cg.scaleBy(x: 1, y: -1)
            for run in CTLineGetGlyphRuns(line) as? [CTRun] ?? [] {
                let attributes = CTRunGetAttributes(run) as NSDictionary
                cg.setFillColor(attributes[Self.dimKey] == nil ? text : dim)
                cg.textPosition = .zero
                CTRunDraw(run, cg, CFRange(location: 0, length: 0))
            }
            cg.restoreGState()
        }
    }
}

/// Where a sample's box was placed, fractions kept.
final class NFontSampleState: @unchecked Sendable {
    var origin = CGPoint.zero
}

/// The sample's room: the whole width on offer, like a CSS block, and one line box per line. A second child is the
/// scroll view, inside the border.
struct NFontSampleFrame: Layout {
    let look: NFontSampleLook
    let state: NFontSampleState

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width.flatMap { $0.isFinite ? $0 : nil }
        return CGSize(width: width ?? look.size.width, height: look.size.height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        state.origin = bounds.origin
        subviews.first?.place(at: bounds.origin, anchor: .topLeading, proposal: ProposedViewSize(bounds.size))
        if subviews.count > 1 {
            let inside = bounds.insetBy(dx: NFontSampleLook.cssBorder, dy: NFontSampleLook.cssBorder)
            subviews[1].place(at: inside.origin, anchor: .topLeading, proposal: ProposedViewSize(inside.size))
        }
    }
}
