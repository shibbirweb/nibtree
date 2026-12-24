import AppKit
import NibtreeUI
import SwiftUI

extension SpeedProbe {
    /// What draws a second time, and small components as they are used.
    static let passCases: [Case] = [
        Case("if, one side") { ProbeIf(on: true, deep: false) },
        Case("if in if") { ProbeIf(on: true, deep: true) },
        Case("modifier") { ProbeBox().modifier(ProbePlain()) },
        Case("onCommand") { ProbeBox().onCommand(#selector(NSText.selectAll(_:)), perform: nil) },
        Case("coordinateSpace") { ProbeBox().coordinateSpace(.named("probe")) },
        Case("focused only") { ProbeFocusKinds(kind: .only) },
        Case("focusable, focused") { ProbeFocusKinds(kind: .both) },
        Case("focusable, focused equals") { ProbeFocusKinds(kind: .equals) },
        Case("focusable, read isFocused") { ProbeIsFocused().focusable(interactions: .edit) },
        Case("focused before focusable") { ProbeFocusKinds(kind: .inside) },
        Case("focused on a leaf of two") { ProbeFocusKinds(kind: .leaf) },
        Case("two leaves") { ProbeStack { ProbeCanvas() } },
        Case("two leaves, clear") { ProbeStack { Color.clear } },
        Case("NIcon") { ProbeStack { NIcon(.search, size: .normal) } },
        Case("NStack of a canvas") { NStack(gap: .none) { ProbeCanvas() }.frame(width: 300, height: 40) },
        Case("NStack with a surface") {
            NStack(gap: .none, surface: .panel) { ProbeCanvas() }.frame(width: 300, height: 40)
        },
        Case("NMarkdownView empty") { ProbeStack { NMarkdownView(source: "", label: "Page") } },
        Case("NRichEditorHost empty") {
            NRichEditorHost(label: "Page") { EmptyView() }.frame(width: 300, height: 40)
        },
        Case("NElementHost empty") { NElementHost(label: "Slot", fill: .grow).frame(width: 300, height: 40) },
        Case("NWindowLayer empty") { NWindowLayer(label: "Merge") { EmptyView() }.frame(width: 300, height: 40) },
    ]
}

private struct ProbePlain: ViewModifier {
    func body(content: Content) -> some View { content }
}

private struct ProbeIf: View {
    let on, deep: Bool

    var body: some View {
        if on {
            if deep {
                ProbeBox()
            } else {
                ProbeBox()
            }
        } else {
            EmptyView()
        }
    }
}

private struct ProbeIsFocused: View {
    @Environment(\.isFocused) private var focused

    var body: some View {
        ProbeBox().opacity(focused ? 0.5 : 1)
    }
}

private struct ProbeFocusKinds: View {
    enum Kind {
        case only, both, equals, inside, leaf
    }

    let kind: Kind
    @FocusState private var focused: Bool
    @FocusState private var part: Int?

    var body: AnyView {
        switch kind {
        case .only: return AnyView(ProbeBox().focused($focused))
        case .both: return AnyView(ProbeBox().focusable(interactions: .edit).focused($focused))
        case .equals: return AnyView(ProbeBox().focusable(interactions: .edit).focused($part, equals: 1))
        case .inside: return AnyView(ProbeBox().focused($focused).focusable(interactions: .edit))
        case .leaf:
            return AnyView(ProbeStack { Color.clear.focusable(interactions: .edit).focused($focused) })
        }
    }
}

struct ProbeKey: LayoutValueKey {
    static let defaultValue = false
}

struct ProbeCanvas: View {
    var body: some View {
        Canvas(opaque: false, rendersAsynchronously: false) { context, size in
            context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(.gray))
        }
    }
}

struct ProbeBox: View {
    var body: some View {
        ProbeCanvas().frame(width: 300, height: 40)
    }
}

struct ProbeStack<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        ProbeLayout {
            ProbeCanvas()
            content
        }
    }
}

struct ProbeLayout: Layout {
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        CGSize(width: 300, height: 40)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for subview in subviews {
            subview.place(at: bounds.origin, proposal: ProposedViewSize(bounds.size))
        }
    }
}

struct ProbeFocus: View {
    let keys: Bool
    @FocusState private var focused: Bool

    var body: some View {
        if keys {
            ProbeBox().focusable(interactions: .edit).focusEffectDisabled().focused($focused)
                .onKeyPress(.space) { .handled }
        } else {
            ProbeBox().focusable(interactions: .edit).focusEffectDisabled().focused($focused)
        }
    }
}

struct ProbeState: View {
    @State private var on = false

    var body: some View {
        ProbeBox().opacity(on ? 0.5 : 1)
    }
}

struct ProbeFocusState: View {
    @FocusState private var on: Bool

    var body: some View {
        ProbeBox().opacity(on ? 0.5 : 1)
    }
}

struct ProbeEnvironment: View {
    @Environment(\.nibtreeStill) private var still

    var body: some View {
        ProbeBox().opacity(still ? 0.5 : 1)
    }
}

struct ProbeVoiceOver: View {
    @Environment(\.accessibilityVoiceOverEnabled) private var on

    var body: some View {
        ProbeBox().opacity(on ? 0.5 : 1)
    }
}

struct ProbeOverlay: View {
    @State private var on = false

    var body: some View {
        ProbeBox().overlay {
            if on {
                Color.red
            }
        }
    }
}
