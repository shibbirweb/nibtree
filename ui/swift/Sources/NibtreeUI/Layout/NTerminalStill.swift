import SwiftUI

/// A terminal nobody types in: a canvas in place of a view of its own.
struct NTerminalStill: View {
    let terminal: NTerminal
    let label: String
    let textSize: NTerminalTextSize
    let ligatures: Bool

    var body: some View {
        // Read here, so new output draws the canvas again.
        let _ = self.terminal.version
        let (terminal, textSize, ligatures) = (terminal, textSize, ligatures)
        Canvas(opaque: false, rendersAsynchronously: false) { context, size in
            MainActor.assumeIsolated {
                let palette = context.environment.nibtreePalette
                let scale = max(1, context.environment.displayScale)
                let metrics = NTerminalMetrics(fontSize: terminal.fontSize ?? textSize.points, ligatures: ligatures)
                terminal.palette = palette
                terminal.fit(size, metrics: metrics)
                let look = NTerminalViewLook(
                    core: terminal.core, metrics: metrics, palette: palette, first: terminal.first)
                context.withCGContext { cg in
                    look.draw(size: size, scale: scale, in: cg)
                }
            }
        }
        .accessibilityElement()
        .accessibilityLabel(label)
        .accessibilityValue(self.terminal.text)
    }
}
