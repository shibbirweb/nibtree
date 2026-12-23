import NibtreeTokens
import SwiftUI

/// The field's text at rest, until the text field takes its place: what is typed, or the placeholder. The part that
/// does not fit is cut off, as a text field scrolls its text.
struct NCommandPaletteQuery: View {
    let look: NCommandPaletteLook
    let query: String

    var body: some View {
        let (look, query) = (look, query)
        Canvas(opaque: false, rendersAsynchronously: false) { context, size in
            MainActor.assumeIsolated {
                let text = query.isEmpty ? look.placeholder : query
                guard !text.isEmpty else {
                    return
                }
                let color = context.environment.nibtreePalette.cgColor(query.isEmpty ? .textFaint : .text)
                let scale = max(1, context.environment.displayScale)
                let layout = NTextEngine.layout(
                    text, font: look.font, kerning: 0, tabular: false, truncate: false, width: nil)
                context.withCGContext { cg in
                    cg.clip(to: CGRect(origin: .zero, size: size))
                    NTextEngine.draw(layout, line: look.line, color: color, strike: nil, scale: scale, in: cg)
                }
            }
        }
        .frame(height: look.line.height)
        .accessibilityHidden(true)
    }
}

/// A section's title, at the end of its line, or the message of an empty list, at the start.
struct NCommandPaletteWords: View {
    let spec: NTextSpec
    let alignment: Alignment

    var body: some View {
        NTextCanvas(spec: spec)
            .accessibilityLabel(spec.text)
            .frame(maxWidth: .infinity, alignment: alignment)
            .padding(.horizontal, GMCommandPaletteTokens.rowPaddingX)
            .frame(height: GMCommandPaletteTokens.rowHeight)
    }
}

/// The line at the bottom or the top of a part of the palette; nothing when the part takes no room.
struct NCommandPaletteLine: View {
    var atTop = false

    var body: some View {
        let atTop = atTop
        Canvas(opaque: false, rendersAsynchronously: false) { context, size in
            MainActor.assumeIsolated {
                let palette = context.environment.nibtreePalette
                let border = min(size.height, NCommandPaletteLook.border)
                context.withCGContext { cg in
                    cg.setFillColor(palette.cgColor(.borderStrong))
                    cg.fill(CGRect(x: 0, y: atTop ? 0 : size.height - border, width: size.width, height: border))
                }
            }
        }
    }
}
