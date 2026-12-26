import AppKit
import NibtreeTokens
import SwiftUI

/// A search field's size: `normal` like Settings' search, `large` like the Welcome page's (on the editor background),
/// `compact` for a panel's filter and `small` for the Git Console's (a set width, smaller text).
public enum NSearchFieldSize: String, CaseIterable, Sendable {
    case normal, large, compact, small
}

/// A filter box with a magnifier and a clear button, like Settings' search: the Swift side of ui/web `SearchField`
/// (docs/components/SearchField.md). Escape clears it, then leaves it. One canvas draws the box, the magnifier and the
/// text (or the placeholder); from the first press, Tab or `autofocus` on it has an `NInputBox` for the text being
/// typed, as `NInput` does. `element` is web-only (the DOM element); its `onkeydown` is `onKey(_:)`.
public struct NSearchField: View {
    @Binding private var value: String
    private let look: NSearchFieldLook
    private let autofocus: Bool
    private let onInput: ((String) -> Void)?
    private var ownerUses: ((NFieldKey) -> Bool)?
    private let origin = NTextState()
    @State private var use = NInputUse()

    public init(
        value: Binding<String>, placeholder: String = "Search", label: String, autofocus: Bool = false,
        size: NSearchFieldSize = .normal, width: NControlWidth = .auto, onInput: ((String) -> Void)? = nil
    ) {
        _value = value
        look = NSearchFieldLook(placeholder: placeholder, label: label, size: size, width: width)
        self.autofocus = autofocus
        self.onInput = onInput
    }

    /// The field with an owner that hears the keys of a list first, such as the welcome screen's projects, which the
    /// arrows pick while the field keeps the keyboard. True keeps a key from the text.
    public func onKey(_ use: @escaping (NFieldKey) -> Bool) -> NSearchField {
        var field = self
        field.ownerUses = use
        return field
    }

    /// The keyboard goes to the field, or stays there.
    private func clear() {
        value = ""
        onInput?("")
        $use.take(.end)
    }

    /// The text, telling the caller what the user typed.
    private var typed: Binding<String> {
        let (value, onInput) = ($value, onInput)
        return Binding(
            get: { value.wrappedValue },
            set: { now in
                value.wrappedValue = now
                onInput?(now)
            })
    }

    /// Whether the field used the key.
    private func press(_ key: NInputKey) -> Bool {
        guard key == .escape else {
            return false
        }
        if value.isEmpty {
            // The key goes on, as on the web: a panel around the field may close.
            use.hand?.leave()
            return false
        }
        clear()
        return true
    }

    public var body: some View {
        let (look, origin, value) = (look, origin, value)
        let shown = use.drawn(value)
        // An autofocused field draws its focus at once; the text field takes over after the first frame.
        let focused = use.isLit || (autofocus && use.hand == nil)
        NSearchFieldFrame(look: look, clearing: !value.isEmpty, origin: origin) {
            Canvas(opaque: false, rendersAsynchronously: false) { context, size in
                MainActor.assumeIsolated {
                    let palette = context.environment.nibtreePalette
                    let scale = max(1, context.environment.displayScale)
                    context.withCGContext { cg in
                        look.draw(
                            value: shown, clearing: !value.isEmpty, focused: focused, origin: origin.origin,
                            size: size, palette: palette, scale: scale, in: cg)
                    }
                }
            }
            .modifier(NSearchFieldSpoken(label: look.label, text: use.hand == nil ? $value : nil))
            .layoutValue(key: NSearchFieldPart.self, value: .face)
            if let hand = use.hand {
                NInputBox(
                    hand: hand, text: typed, font: look.font, line: look.line, label: look.label,
                    placeholder: look.placeholder, usesEscape: !value.isEmpty, onFocus: { use.heard(focus: $0) },
                    onKey: { press($0) }, onPress: ownerUses)
            }
            if !value.isEmpty {
                NSearchFieldClear(side: look.clearSide, action: clear)
                    .layoutValue(key: NSearchFieldPart.self, value: .clear)
            }
        }
        // `width: 100%` fills a column even where the column keeps its children at their own width.
        .layoutValue(key: NStackAlignSelf.self, value: look.width == .fill ? .stretch : nil)
        .modifier(NInputRest(isUsed: use.hand != nil) { $use.take(look.inText($0)) })
        .modifier(NInputAutofocus(isOn: autofocus) { $use.take(.all) })
    }
}

/// The field for VoiceOver until its text field speaks for itself.
private struct NSearchFieldSpoken: ViewModifier {
    let label: String
    let text: Binding<String>?

    func body(content: Content) -> some View {
        if let text {
            content.accessibilityRepresentation { TextField(label, text: text) }
        } else {
            content.accessibilityHidden(true)
        }
    }
}

/// The clear button: a small x that darkens its square on hover, with its "Clear" tooltip.
private struct NSearchFieldClear: View {
    let side: CGFloat
    let action: () -> Void
    @State private var hovering = false

    var body: some View {
        let hovered = hovering
        Canvas(opaque: false, rendersAsynchronously: false) { context, size in
            MainActor.assumeIsolated {
                let palette = context.environment.nibtreePalette
                let scale = max(1, context.environment.displayScale)
                context.withCGContext { cg in
                    if hovered {
                        let radius = GMRadius.small
                        cg.addPath(
                            CGPath(
                                roundedRect: CGRect(origin: .zero, size: size), cornerWidth: radius,
                                cornerHeight: radius, transform: nil))
                        cg.setFillColor(palette.cgColor(.hover))
                        cg.fillPath()
                    }
                    let points = NIconSize.compact.points
                    let color = palette.cgColor(.textDim)
                    let key = NIconImages.Key(
                        name: .x, points: points, lineWidth: NIconStroke.normal.width, scale: scale, color: color)
                    guard let image = NIconImages.image(key, color: color) else {
                        return
                    }
                    let corner = ((size.width - points) / 2 * scale).rounded() / scale
                    cg.translateBy(x: corner, y: corner + points)
                    cg.scaleBy(x: 1, y: -1)
                    cg.draw(image, in: CGRect(x: 0, y: 0, width: points, height: points))
                }
            }
        }
        .frame(width: side, height: side)
        .contentShape(Rectangle())
        .onTapGesture(perform: action)
        .onHover { inside in
            hovering = inside
            if inside {
                NHoverHelpHost.show(Self.title)
            } else {
                NHoverHelpHost.hide(Self.title)
            }
        }
        .accessibilityElement()
        .accessibilityLabel(Self.title)
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { action() }
    }

    private static let title = "Clear"
}
