import NibtreeTokens
import SwiftUI

/// One choice of an `NChoiceMenu`: its value, its label and a line of description.
public struct NChoiceMenuItem<Value: Hashable & Sendable>: Sendable {
    public let value: Value
    public let label: String
    public let description: String?

    public init(value: Value, label: String, description: String? = nil) {
        self.value = value
        self.label = label
        self.description = description
    }
}

/// A menu of one-of choices inside an `NPopover`, like Keep Awake's: a bold title with its current status, a line, then
/// each choice with a radio mark and a line of description. The Swift side of ui/web `ChoiceMenu`
/// (docs/components/ChoiceMenu.md). A click picks; with the keyboard's focus, Up and Down light a choice, around the
/// ends, and Return or Space picks it. `onchange` hears every pick, of the chosen one too.
///
/// One canvas draws the whole menu; the line under the head reaches past it on both sides into the popover's padding.
/// VoiceOver reads the choices as buttons, the chosen one as selected.
public struct NChoiceMenu<Value: Hashable & Sendable>: View {
    private let title: String
    private let status: String
    private let choices: [NChoiceMenuItem<Value>]
    @Binding private var value: Value
    private let onchange: ((Value) -> Void)?
    private let look: NChoiceMenuLook
    @State private var hovered: Int?
    /// The choice the arrow keys are on; none until one is pressed.
    @State private var current: Int?

    public init(
        title: String, status: String = "", choices: [NChoiceMenuItem<Value>], value: Binding<Value>,
        onchange: ((Value) -> Void)? = nil
    ) {
        self.title = title
        self.status = status
        self.choices = choices
        _value = value
        self.onchange = onchange
        look = NChoiceMenuLook(
            title: title, status: status, labels: choices.map(\.label), descriptions: choices.map(\.description),
            chosen: choices.firstIndex { $0.value == value.wrappedValue })
    }

    private func choose(_ index: Int) {
        guard choices.indices.contains(index) else {
            return
        }
        value = choices[index].value
        onchange?(choices[index].value)
    }

    private func press(_ key: KeyEquivalent) -> KeyPress.Result {
        switch key {
        case .upArrow, .downArrow:
            let next = NChoiceMenuLook.step(from: current, down: key == .downArrow, count: choices.count)
            current = next
            return next == nil ? .ignored : .handled
        default:
            guard let current else {
                return .ignored
            }
            choose(current)
            return .handled
        }
    }

    public var body: some View {
        let (look, hot, lit) = (look, hovered, current)
        NChoiceMenuFrame(look: look) {
            Canvas(opaque: false, rendersAsynchronously: false) { context, _ in
                MainActor.assumeIsolated {
                    let palette = context.environment.nibtreePalette
                    let scale = max(1, context.environment.displayScale)
                    let focused = context.environment.isFocused ? lit : nil
                    context.withCGContext { cg in
                        look.draw(hovered: hot, focused: focused, palette: palette, scale: scale, in: cg)
                    }
                }
            }
        }
        .contentShape(Rectangle())
        .onContinuousHover { phase in
            switch phase {
            case .active(let spot):
                hovered = look.placed.index(at: spot)
            case .ended:
                hovered = nil
            }
        }
        .onTapGesture(coordinateSpace: .local) { spot in
            if let index = look.placed.index(at: spot) {
                // A click leaves no choice lit, like the web's `:focus-visible`.
                current = nil
                choose(index)
            }
        }
        .focusable(!choices.isEmpty, interactions: .edit)
        .focusEffectDisabled()
        .onKeyPress(keys: [.upArrow, .downArrow, .return, .space]) { event in press(event.key) }
        .accessibilityRepresentation {
            VStack {
                if !status.isEmpty {
                    Text(status)
                }
                ForEach(choices.indices, id: \.self) { index in
                    Button(choices[index].label) { choose(index) }
                        .accessibilityHint(choices[index].description ?? "")
                        .accessibilityAddTraits(choices[index].value == value ? .isSelected : [])
                }
            }
            .accessibilityElement(children: .contain)
            .accessibilityLabel(title)
        }
    }
}
