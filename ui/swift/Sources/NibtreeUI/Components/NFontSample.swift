import NibtreeTokens
import SwiftUI

/// Some words of a sample line, dim or bold on their own.
public struct NSamplePart: Hashable, Sendable {
    public let text: String
    public let dim: Bool
    public let bold: Bool

    public init(_ text: String, dim: Bool = false, bold: Bool = false) {
        self.text = text
        self.dim = dim
        self.bold = bold
    }
}

/// One line of a font sample: its `parts`, then its `text`. A line with neither is a blank line.
public struct NSampleLine: Hashable, Sendable {
    public let text: String
    public let dim: Bool
    public let parts: [NSamplePart]

    public init(_ text: String = "", dim: Bool = false, parts: [NSamplePart] = []) {
        self.text = text
        self.dim = dim
        self.parts = parts
    }
}

/// A few lines of sample text in a chosen font, like Settings' editor and terminal previews: the Swift side of ui/web
/// `FontSample` (docs/components/FontSample.md). The font, sizes, weights and spacing are the user's settings, so they
/// are numbers here, as on the web. Lines never wrap: a line wider than the box scrolls it sideways, under macOS's own
/// scroll bar (the web's takes room below the lines). The words are drawn, so they cannot be selected.
public struct NFontSample: View {
    public enum Variant: String, CaseIterable, Sendable {
        case editor, terminal
    }

    private let look: NFontSampleLook
    private let state = NFontSampleState()
    private let label: String

    public init(
        lines: [NSampleLine], label: String, variant: Variant = .editor, fontFamily: String? = nil,
        fontSize: Double? = nil, fontWeight: Int? = nil, boldWeight: Int? = nil, letterSpacing: Double? = nil,
        lineHeight: Double? = nil, ligatures: Bool = true
    ) {
        look = NFontSampleLook.shared(
            NFontSampleLook.Key(
                lines: lines, variant: variant, fontFamily: fontFamily, fontSize: fontSize ?? Double(GMFontSize.ui),
                fontWeight: fontWeight ?? 400, boldWeight: boldWeight ?? 700, letterSpacing: letterSpacing ?? 0,
                lineHeight: lineHeight ?? 1, ligatures: ligatures))
        self.label = label
    }

    public var body: some View {
        let (look, state) = (look, state)
        // A scroll view (an AppKit view) costs many times a canvas, so there is one only when a line needs it.
        ViewThatFits(in: .horizontal) {
            NFontSampleFrame(look: look, state: state) {
                NFontSampleFace(look: look, state: state, box: true, words: true)
            }
            NFontSampleFrame(look: look, state: state) {
                NFontSampleFace(look: look, state: state, box: true, words: false)
                ScrollView(.horizontal) {
                    NFontSampleFace(look: look, state: state, box: false, words: true)
                        .frame(width: look.innerSize.width, height: look.innerSize.height)
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label)
    }
}

/// The border and background, the lines, or both in one canvas.
private struct NFontSampleFace: View {
    let look: NFontSampleLook
    let state: NFontSampleState
    let box: Bool
    let words: Bool

    var body: some View {
        let (look, state, box, words) = (look, state, box, words)
        Canvas(opaque: false, rendersAsynchronously: false) { context, size in
            MainActor.assumeIsolated {
                let palette = context.environment.nibtreePalette
                let scale = max(1, context.environment.displayScale)
                context.withCGContext { cg in
                    if box {
                        look.drawBox(size: size, palette: palette, in: cg)
                    }
                    if words {
                        look.drawWords(at: box ? state.origin : nil, palette: palette, scale: scale, in: cg)
                    }
                }
            }
        }
    }
}
