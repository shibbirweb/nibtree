import NibtreeUI
import SwiftUI

extension SpeedProbe {
    /// What draws a second time, and small components as they are used.
    static let passCases: [Case] = [
        Case("onChange initial") { ProbeBox().onChange(of: 1, initial: true) {} },
        Case("onChange initial, same state") { ProbeWrites(changes: false) },
        Case("onChange initial, new state") { ProbeWrites(changes: true) },
        Case("onAppear, new state") { ProbeAppears() },
        Case("zIndex, onAppear, onDisappear") { ProbeBox().zIndex(1).onAppear {}.onDisappear {} },
        Case("NIcon") { ProbeStack { NIcon(.search, size: .normal) } },
        Case("NSpinner") { ProbeStack { NSpinner(label: "Loading", size: .small) } },
        Case("NButton") { ProbeStack { NButton("Retry", size: .small) {} } },
        Case("NMarkdownView empty") { ProbeStack { NMarkdownView(source: "", label: "Page") } },
        Case("NRichEditorHost empty") {
            NRichEditorHost(label: "Page") { EmptyView() }.frame(width: 300, height: 40)
        },
        Case("NElementHost empty") { NElementHost(label: "Slot", fill: .grow).frame(width: 300, height: 40) },
        Case("NWindowLayer empty") { NWindowLayer(label: "Merge") { EmptyView() }.frame(width: 300, height: 40) },
    ]
}

extension SpeedProbe {
    /// The heights of a text area of 17.4 point lines, as each view around it reports them.
    static func measureTextArea() {
        let area = NTextArea(value: .constant("Round tax"), mono: true)
        let stack = NStack(paddingX: .md, paddingY: .xs) { area }
        let erased = NStack(paddingX: .md, paddingY: .xs) { AnyView(area) }
        let list = VStack {
            ProbeHeight(name: "text area") { area }
            ProbeHeight(name: "stack") { stack }
            ProbeHeight(name: "stack, erased inside") { erased }
            ProbeHeight(name: "erased stack") { AnyView(erased) }
            ProbeHeight(name: "erased stack, layoutValue") {
                AnyView(erased).layoutValue(key: ProbeKey.self, value: true)
            }
            ProbeHeight(name: "plain layout of 70.17") { ProbeFixed(height: 70.17) { ProbeCanvas() } }
        }
        .frame(width: 460)
        .nibtreeTheme()
        let renderer = ImageRenderer(content: list)
        renderer.scale = 2
        _ = renderer.cgImage
    }
}

/// Prints its child's height each time it is asked for its own.
private struct ProbeHeight: Layout {
    let name: String

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let size = subviews.first?.sizeThatFits(ProposedViewSize(width: 400, height: nil)) ?? .zero
        print("height \(name): \(size.height)")
        return size
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        subviews.first?.place(at: bounds.origin, proposal: ProposedViewSize(bounds.size))
    }
}

private struct ProbeFixed: Layout {
    let height: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        CGSize(width: proposal.width ?? 100, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        subviews.first?.place(at: bounds.origin, proposal: ProposedViewSize(bounds.size))
    }
}

private struct ProbeWrites: View {
    let changes: Bool
    @State private var value = 0

    var body: some View {
        ProbeBox().opacity(value == 0 ? 1 : 0.5).onChange(of: 1, initial: true) { value = changes ? 1 : 0 }
    }
}

private struct ProbeAppears: View {
    @State private var on = false

    var body: some View {
        ProbeBox().opacity(on ? 0.5 : 1).onAppear { on = true }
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
