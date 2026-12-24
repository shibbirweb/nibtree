import NibtreeUI
import SwiftUI

/// Temporary, for part 58 of docs/plans/tasks/swift-ui-library: `--probe` prints what one modifier or small view adds
/// to 200 copies of a plain box, timed like `ParityRunner`'s bench.
@MainActor
enum SpeedProbe {
    private static let copies = 200
    private static let shown = 21

    static func runIfRequested() -> Bool {
        guard CommandLine.arguments.contains("--probe") else {
            return false
        }
        pthread_set_qos_class_self_np(QOS_CLASS_USER_INTERACTIVE, 0)
        measureTextArea()
        let cases = Self.cases + Self.partCases + Self.passCases
        var best = Array(repeating: Double.infinity, count: cases.count)
        // Round after round, so a slow moment of the machine does not fall on one case.
        for round in 0..<8 {
            for (index, one) in cases.enumerated() {
                let ms = autoreleasepool { time(one.make) }
                if round > 0 {
                    best[index] = min(best[index], ms)
                }
            }
        }
        let base = best.first ?? 0
        for (one, ms) in zip(cases, best) {
            let name = one.name.padding(toLength: 34, withPad: " ", startingAt: 0)
            print("probe \(name) \(String(format: "%6.1f  %+6.1f", ms, ms - base))")
        }
        return true
    }

    private static func time(_ make: @escaping @MainActor () -> AnyView) -> Double {
        let start = DispatchTime.now().uptimeNanoseconds
        let list = VStack(spacing: 0) {
            ForEach(0..<shown, id: \.self) { _ in make() }
            ForEach(shown..<copies, id: \.self) { _ in make() }.hidden()
        }
        .frame(width: 1000, height: 800, alignment: .topLeading)
        .clipped()
        .nibtreeTheme()
        let renderer = ImageRenderer(content: list)
        renderer.scale = 2
        _ = renderer.cgImage
        return Double(DispatchTime.now().uptimeNanoseconds - start) / 1_000_000
    }

    struct Case {
        let name: String
        let make: @MainActor () -> AnyView

        init<Content: View>(_ name: String, @ViewBuilder _ view: @escaping @MainActor () -> Content) {
            self.name = name
            make = { AnyView(view()) }
        }
    }

    private static let cases: [Case] = [
        Case("base") { ProbeBox() },
        Case("base again") { ProbeBox() },
        Case("layoutValue") { ProbeBox().layoutValue(key: ProbeKey.self, value: true) },
        Case("layoutValue x3") {
            ProbeBox().layoutValue(key: ProbeKey.self, value: true).layoutValue(key: ProbeKey.self, value: false)
                .layoutValue(key: ProbeKey.self, value: true)
        },
        Case("a11y element") { ProbeBox().accessibilityElement(children: .contain) },
        Case("a11y label") { ProbeBox().accessibilityLabel("Label") },
        Case("a11y element, label") { ProbeBox().accessibilityElement(children: .contain).accessibilityLabel("Label") },
        Case("a11y element, label, traits") {
            ProbeBox().accessibilityElement(children: .contain).accessibilityLabel("Label")
                .accessibilityAddTraits(.isModal)
        },
        Case("a11y hidden") { ProbeBox().accessibilityHidden(true) },
        Case("a11y representation") { ProbeBox().accessibilityRepresentation { Text("Label") } },
        Case("onHover") { ProbeBox().onHover { _ in } },
        Case("onContinuousHover") { ProbeBox().onContinuousHover { _ in } },
        Case("onTapGesture") { ProbeBox().onTapGesture {} },
        Case("onTapGesture local") { ProbeBox().onTapGesture(coordinateSpace: .local) { _ in } },
        Case("contentShape") { ProbeBox().contentShape(Rectangle()) },
        Case("gesture drag") { ProbeBox().gesture(DragGesture().onChanged { _ in }) },
        Case("focusable") { ProbeBox().focusable(interactions: .edit) },
        Case("focusable false") { ProbeBox().focusable(false) },
        Case("focusable, no ring") { ProbeBox().focusable(interactions: .edit).focusEffectDisabled() },
        Case("focusable, ring, focused") { ProbeFocus(keys: false) },
        Case("focusable, ring, focused, keys") { ProbeFocus(keys: true) },
        Case("onKeyPress") { ProbeBox().onKeyPress(.space) { .handled } },
        Case("onChange") { ProbeBox().onChange(of: 1) {} },
        Case("onAppear") { ProbeBox().onAppear {} },
        Case("onDisappear") { ProbeBox().onDisappear {} },
        Case("onAppear, onDisappear") { ProbeBox().onAppear {}.onDisappear {} },
    ]

    private static let partCases: [Case] = [
        Case("State") { ProbeState() },
        Case("FocusState") { ProbeFocusState() },
        Case("Environment") { ProbeEnvironment() },
        Case("VoiceOver environment") { ProbeVoiceOver() },
        Case("environment write") { ProbeBox().environment(\.nibtreeStill, false) },
        Case("clipped") { ProbeBox().clipped() },
        Case("clipShape") { ProbeBox().clipShape(RoundedRectangle(cornerRadius: 6)) },
        Case("opacity 1") { ProbeBox().opacity(1) },
        Case("allowsHitTesting") { ProbeBox().allowsHitTesting(true) },
        Case("zIndex") { ProbeBox().zIndex(1) },
        Case("offset") { ProbeBox().offset(x: 1) },
        Case("frame max") { ProbeBox().frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading) },
        Case("background canvas") { ProbeBox().background { ProbeCanvas() } },
        Case("overlay empty") { ProbeBox().overlay { EmptyView() } },
        Case("overlay if") { ProbeOverlay() },
        Case("stack and canvas") { ProbeStack { ProbeCanvas() } },
        Case("stack") { ProbeStack { EmptyView() } },
        Case("stack in stack") { ProbeStack { ProbeStack { EmptyView() } } },
        Case("ViewThatFits") {
            ViewThatFits(in: .vertical) {
                ProbeBox()
                ScrollView { ProbeBox() }
            }
        },
        Case("GeometryReader") { GeometryReader { _ in ProbeBox() }.frame(width: 300, height: 40) },
        Case("ScrollView") { ScrollView { ProbeBox() }.frame(width: 300, height: 40) },
        Case("onGeometryChange") { ProbeBox().onGeometryChange(for: CGSize.self, of: \.size) { _ in } },
        Case("NStack box") { NStack(gap: .none) { ProbeBox() } },
        Case("NText") { ProbeStack { NText("No files match") } },
        Case("NEmptyState panel") { ProbeStack { NEmptyState(title: "No files match", variant: .panel) } },
        Case("NEmptyState") { ProbeStack { NEmptyState(title: "cart.ts", hint: "An editor group") } },
        Case("NInput") { ProbeStack { NInput(value: .constant(""), placeholder: "Search", label: "Search") } },
    ]
}

extension SpeedProbe {
    /// What draws a second time, and small components as they are used.
    fileprivate static let passCases: [Case] = [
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
    fileprivate static func measureTextArea() {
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

private struct ProbeKey: LayoutValueKey {
    static let defaultValue = false
}

private struct ProbeCanvas: View {
    var body: some View {
        Canvas(opaque: false, rendersAsynchronously: false) { context, size in
            context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(.gray))
        }
    }
}

private struct ProbeBox: View {
    var body: some View {
        ProbeCanvas().frame(width: 300, height: 40)
    }
}

private struct ProbeStack<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        ProbeLayout {
            ProbeCanvas()
            content
        }
    }
}

private struct ProbeLayout: Layout {
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        CGSize(width: 300, height: 40)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for subview in subviews {
            subview.place(at: bounds.origin, proposal: ProposedViewSize(bounds.size))
        }
    }
}

private struct ProbeFocus: View {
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

private struct ProbeState: View {
    @State private var on = false

    var body: some View {
        ProbeBox().opacity(on ? 0.5 : 1)
    }
}

private struct ProbeFocusState: View {
    @FocusState private var on: Bool

    var body: some View {
        ProbeBox().opacity(on ? 0.5 : 1)
    }
}

private struct ProbeEnvironment: View {
    @Environment(\.nibtreeStill) private var still

    var body: some View {
        ProbeBox().opacity(still ? 0.5 : 1)
    }
}

private struct ProbeVoiceOver: View {
    @Environment(\.accessibilityVoiceOverEnabled) private var on

    var body: some View {
        ProbeBox().opacity(on ? 0.5 : 1)
    }
}

private struct ProbeOverlay: View {
    @State private var on = false

    var body: some View {
        ProbeBox().overlay {
            if on {
                Color.red
            }
        }
    }
}
