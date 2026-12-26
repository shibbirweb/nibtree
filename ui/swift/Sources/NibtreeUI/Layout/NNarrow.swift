import NibtreeTokens
import SwiftUI

/// How narrow a panel is (`panelSize` in ui/web logic/breakpoints.ts), the narrowest first.
enum NPanelSize: Int, Comparable, Sendable {
    case tiny, narrow, compact, medium, wide

    init(width: CGFloat) {
        self =
            if width < GMBreakpoint.panelTiny {
                .tiny
            } else if width < GMBreakpoint.panelNarrow {
                .narrow
            } else if width < GMBreakpoint.panelCompact {
                .compact
            } else if width < GMBreakpoint.panelMedium {
                .medium
            } else {
                .wide
            }
    }

    static func < (left: NPanelSize, right: NPanelSize) -> Bool { left.rawValue < right.rawValue }
}

/// A width at which something steps aside in a `responsive` `NStack` or `NToolbar`: under 220 points (tiny), 320
/// (narrow), 480 (compact) or 600 (medium).
public enum NNarrowStep: String, CaseIterable, Sendable {
    case tiny, narrow, compact, medium

    private var size: NPanelSize {
        switch self {
        case .tiny: .tiny
        case .narrow: .narrow
        case .compact: .compact
        case .medium: .medium
        }
    }

    /// Whether a bar is this narrow or narrower. One that was not measured, or no bar at all, never is.
    func holds(for bar: NPanelSize?) -> Bool {
        bar.map { $0 <= size } ?? false
    }
}

private struct NBarSizeKey: EnvironmentKey {
    static let defaultValue: NPanelSize? = nil
}

extension EnvironmentValues {
    /// How narrow the nearest responsive bar is.
    var nibtreeBarSize: NPanelSize? {
        get { self[NBarSizeKey.self] }
        set { self[NBarSizeKey.self] = newValue }
    }
}

/// Measures a responsive bar, `padding` at both sides left out, and tells what is inside how narrow it is. The first
/// frame shows everything, as on the web: a bar knows its width only once it is laid out.
struct NMeasuresBar: ViewModifier {
    let padding: CGFloat
    @State private var size: NPanelSize?

    func body(content: Content) -> some View {
        let padding = padding
        content
            .environment(\.nibtreeBarSize, size)
            .onGeometryChange(for: NPanelSize.self) { NPanelSize(width: $0.size.width - padding) } action: {
                size = $0
            }
    }
}

/// Takes its content out of a bar that is as narrow as `step`, with the gap beside it. Only for what has a step, as
/// reading the bar's width costs every view that does.
struct NStepsAside<Content: View>: View {
    let step: NNarrowStep
    let content: Content
    @Environment(\.nibtreeBarSize) private var bar

    init(at step: NNarrowStep, @ViewBuilder content: () -> Content) {
        self.step = step
        self.content = content()
    }

    var body: some View {
        if !step.holds(for: bar) {
            content
        }
    }
}

/// In a bar as narrow as `step`, a dot in place of its content. VoiceOver still reads `label`.
struct NTurnsToDot<Content: View>: View {
    let step: NNarrowStep
    let size: CGFloat
    let color: GMColorToken
    let label: String
    let content: Content
    @Environment(\.nibtreeBarSize) private var bar
    @Environment(\.nibtreePalette) private var palette

    init(at step: NNarrowStep, size: CGFloat, color: GMColorToken, label: String, @ViewBuilder content: () -> Content) {
        self.step = step
        self.size = size
        self.color = color
        self.label = label
        self.content = content()
    }

    var body: some View {
        if step.holds(for: bar) {
            Circle()
                .fill(palette.color(color))
                .frame(width: size, height: size)
                .accessibilityElement()
                .accessibilityLabel(label)
        } else {
            content
        }
    }
}
