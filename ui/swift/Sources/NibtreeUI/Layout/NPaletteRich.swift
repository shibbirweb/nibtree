import AppKit
import CoreText
import NibtreeTokens

/// A palette row's title or folder: one line of pieces, each in the row's color or dim (a command's category), with
/// its matched characters semibold in the accent color, cut with an ellipsis in the line's own color and weight
/// where the room ends (CSS `text-overflow: ellipsis` on the span).
struct NPaletteRich: Sendable {
    /// Which color a run takes.
    enum Ink: Int, Sendable {
        case base, dim, accent
        /// The line's own color on a tint, for what a search found in a file.
        case marked
    }

    struct Piece: Hashable, Sendable {
        let text: String
        let ranges: [Range<Int>]
        let dim: Bool
    }

    /// Marks each run's ink in the attributed string.
    nonisolated static let inkKey = NSAttributedString.Key("NibtreePaletteInk")

    /// A line begins at the left also when its first letter is an Arabic one, as in the page.
    @MainActor private static let leftToRight: NSParagraphStyle = {
        let style = NSMutableParagraphStyle()
        style.baseWritingDirection = .leftToRight
        return style.copy() as? NSParagraphStyle ?? style
    }()

    let pieces: [Piece]
    let size: CGFloat
    /// In the font of code.
    let mono: Bool
    /// What matches is marked, not bold in the accent color.
    let marks: Bool
    let line: NLineBox

    var isEmpty: Bool { pieces.allSatisfy(\.text.isEmpty) }

    private struct Key: Hashable {
        let pieces: [Piece]
        let size: CGFloat
        let mono: Bool
        let marks: Bool
        let width: CGFloat?
    }

    /// Laid-out lines, shared like `NTextEngine`'s: a palette shows the same names again and again.
    @MainActor private static var laidOut: [Key: (line: CTLine, width: CGFloat)] = [:]

    @MainActor
    init(pieces: [Piece], size: CGFloat, mono: Bool = false, marks: Bool = false) {
        self.pieces = pieces
        self.size = size
        self.mono = mono
        self.marks = marks
        line = NTextMetrics.lineBox(NTypography.FontKey(GMTextStyles.body, size: size, mono: mono), lineHeight: nil)
    }

    /// The line in `width` points (nil for its natural width) and how wide it is.
    @MainActor
    func layout(width: CGFloat?) -> (line: CTLine, width: CGFloat) {
        // Rounded up to WebKit's 1/64 steps, as NTextEngine does.
        let limit = width.map { ($0 * 64).rounded(.up) / 64 }
        let key = Key(pieces: pieces, size: size, mono: mono, marks: marks, width: limit)
        if let kept = Self.laidOut[key] {
            return kept
        }
        let string = attributed()
        let full = CTLineCreateWithAttributedString(string)
        var shown = full
        if let limit, CGFloat(CTLineGetTypographicBounds(full, nil, nil, nil)) > limit + 0.01 {
            shown = truncated(string, full: full, limit: limit)
        }
        let made = (shown, CGFloat(CTLineGetTypographicBounds(shown, nil, nil, nil)))
        if Self.laidOut.count >= 4000 {
            Self.laidOut.removeAll(keepingCapacity: true)
        }
        Self.laidOut[key] = made
        return made
    }

    @MainActor
    private func font(strong: Bool) -> NSFont {
        NTypography.nsFont(
            NTypography.FontKey(
                GMTextStyles.body, size: size, weight: strong ? GMFontWeight.semibold : nil, mono: mono))
    }

    @MainActor
    private func run(_ text: String, ink: Ink) -> NSAttributedString {
        let made = NSMutableAttributedString(
            attributedString: NTextEngine.attributed(
                text, font: font(strong: ink == .accent), kerning: 0, tabular: false))
        made.addAttribute(Self.inkKey, value: ink.rawValue, range: NSRange(location: 0, length: made.length))
        return made
    }

    @MainActor
    private func attributed() -> NSAttributedString {
        let built = NSMutableAttributedString()
        let found: Ink = marks ? .marked : .accent
        for piece in pieces {
            for part in NHighlightParts.parts(piece.text, ranges: piece.ranges) where !part.text.isEmpty {
                built.append(run(part.text, ink: part.match ? found : piece.dim ? .dim : .base))
            }
        }
        built.addAttribute(
            .paragraphStyle, value: Self.leftToRight, range: NSRange(location: 0, length: built.length))
        return built
    }

    /// The line cut to `limit` with an ellipsis in the line's own color and weight. Like WebKit, the first character
    /// always stays, with the ellipsis after it even when that overflows: the span clips what does not fit.
    @MainActor
    private func truncated(_ string: NSAttributedString, full: CTLine, limit: CGFloat) -> CTLine {
        let dots = run("\u{2026}", ink: .base)
        let first = (string.string as NSString).rangeOfComposedCharacterSequence(at: 0)
        let head = NSMutableAttributedString(attributedString: string.attributedSubstring(from: first))
        head.append(dots)
        let shortest = CTLineCreateWithAttributedString(head)
        if CGFloat(CTLineGetTypographicBounds(shortest, nil, nil, nil)) > limit {
            return shortest
        }
        return CTLineCreateTruncatedLine(full, Double(limit), .end, CTLineCreateWithAttributedString(dots)) ?? full
    }

    /// Draws `ctLine` with its top left at the context's origin, each run in its ink's color, the baseline on a whole
    /// device pixel (`phase` is how far below one the origin sits), without font smoothing. `tint` lies behind what is
    /// marked.
    static func draw(
        _ ctLine: CTLine, line: NLineBox, colors: [CGColor], tint: CGColor? = nil, scale: CGFloat, phase: CGFloat,
        in cg: CGContext
    ) {
        let baseline = ((line.baseline + phase) * scale).rounded() / scale - phase
        cg.setShouldSmoothFonts(false)
        cg.textMatrix = .identity
        for run in CTLineGetGlyphRuns(ctLine) as? [CTRun] ?? [] {
            let attributes = CTRunGetAttributes(run) as NSDictionary
            let ink = (attributes[inkKey] as? Int) ?? Ink.base.rawValue
            if ink == Ink.marked.rawValue, let tint {
                NHighlightLook.fill(run, of: ctLine, baseline: baseline, color: tint, radius: GMRadius.tiny, in: cg)
            }
            cg.saveGState()
            cg.setFillColor(colors[min(max(0, ink), colors.count - 1)])
            cg.translateBy(x: 0, y: baseline)
            cg.scaleBy(x: 1, y: -1)
            cg.textPosition = .zero
            CTRunDraw(run, cg, CFRange(location: 0, length: 0))
            cg.restoreGState()
        }
    }
}
