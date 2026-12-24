import NibtreeTokens
import SwiftUI

/// A canvas over the whole screen: its background, its state's icon and words, or both. The words go on a canvas of
/// their own once a terminal is mounted, as they lie over it.
struct NTerminalScreenFace: View {
    let look: NTerminalScreenLook
    var fills = true
    var words = true
    var showsDetail = true

    var body: some View {
        let (look, fills, words, showsDetail) = (look, fills, words, showsDetail)
        let spoken = words ? look.spoken(detail: showsDetail) : ""
        Canvas(opaque: false, rendersAsynchronously: false) { context, size in
            MainActor.assumeIsolated {
                let palette = context.environment.nibtreePalette
                let scale = max(1, context.environment.displayScale)
                context.withCGContext { cg in
                    if fills {
                        cg.setFillColor(palette.cgColor(.editorBg))
                        cg.fill(CGRect(origin: .zero, size: size))
                    }
                    if words {
                        look.draw(size: size, showsDetail: showsDetail, palette: palette, scale: scale, in: cg)
                    }
                }
            }
        }
        .accessibilityLabel(spoken)
        .accessibilityHidden(spoken.isEmpty)
    }
}

/// The failed detail as SwiftUI's own text, which can be selected, moved onto WebKit's line boxes like a selectable
/// `NText`.
struct NTerminalScreenDetail: View {
    let spec: NTextSpec
    @Environment(\.nibtreePalette) private var palette

    var body: some View {
        let line = spec.line
        Text(spec.text)
            .font(NTypography.font(spec.font))
            .foregroundStyle(palette.color(spec.tone))
            .multilineTextAlignment(.center)
            .lineSpacing(max(0, line.between))
            .fixedSize(horizontal: false, vertical: true)
            .padding(EdgeInsets(top: line.top, leading: 0, bottom: line.bottom, trailing: 0))
            .textSelection(.enabled)
    }
}

/// The outline while files are dragged over the screen.
struct NTerminalScreenDrop: View {
    var body: some View {
        Canvas(opaque: false, rendersAsynchronously: false) { context, size in
            MainActor.assumeIsolated {
                let palette = context.environment.nibtreePalette
                context.withCGContext { cg in
                    NTerminalScreenLook.drawDrop(size: size, palette: palette, in: cg)
                }
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// The bell: the text color over the screen, fading out from the moment it is there.
struct NTerminalScreenFlash: View {
    @State private var faded = false
    @Environment(\.nibtreePalette) private var palette

    var body: some View {
        Rectangle()
            .fill(palette.color(.text))
            .opacity(faded ? 0 : NTerminalScreenLook.flashShare)
            .animation(.easeOut(duration: GMMotion.flash), value: faded)
            .onAppear { faded = true }
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}
