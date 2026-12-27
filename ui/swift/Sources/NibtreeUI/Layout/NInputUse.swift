import SwiftUI

/// What a view that draws a field knows of its text field: none until the first press or Tab, and then one that stays,
/// so that a layer that closes can give it the keyboard back.
struct NInputUse {
    enum Phase {
        case rest
        /// It asked for the keyboard; its text field comes with the next frame.
        case coming
        case typing
    }

    fileprivate(set) var hand: NInputHand?
    private(set) var phase = Phase.rest

    init() {}

    fileprivate init(coming hand: NInputHand) {
        self.hand = hand
        phase = .coming
    }

    /// Whether the field shows its focus.
    var isLit: Bool { phase != .rest }

    /// What the canvas draws for `value`; nil while the text field shows it. The placeholder is always the canvas's.
    func drawn(_ value: String) -> String? {
        phase == .typing && !value.isEmpty ? nil : value
    }

    mutating func heard(focus: Bool) {
        phase = focus ? .typing : .rest
    }
}

extension Binding where Value == NInputUse {
    /// Gives the keyboard to the field, making its text field the first time.
    @MainActor
    func take(_ start: NInputStart) {
        let hand = wrappedValue.hand ?? NInputHand()
        if wrappedValue.hand == nil {
            wrappedValue = NInputUse(coming: hand)
        }
        hand.take(start)
    }
}

/// A field that has no text field yet: a press puts the caret at the pointer and its drag selects, and Tab, or a
/// dialog that opens, selects all.
struct NInputRest: ViewModifier {
    let isUsed: Bool
    var isEnabled = true
    let take: (NInputStart) -> Void
    @FocusState private var focused: Bool

    func body(content: Content) -> some View {
        content
            .focusable(isEnabled && !isUsed, interactions: .edit)
            .focusEffectDisabled()
            .focused($focused)
            .onChange(of: focused) { _, now in
                if now, isEnabled, !isUsed {
                    take(.all)
                }
            }
            .gesture(
                DragGesture(minimumDistance: 0, coordinateSpace: .local).onChanged { drag in
                    if isEnabled {
                        take(.points(from: drag.startLocation, to: drag.location))
                    }
                })
    }
}

/// Gives a field the keyboard when it shows. After the first frame: a picture drawn at once (ImageRenderer cannot draw
/// an AppKit field) keeps the canvas's look.
struct NInputAutofocus: ViewModifier {
    let isOn: Bool
    let take: () -> Void

    func body(content: Content) -> some View {
        if isOn {
            content.onAppear { DispatchQueue.main.async { take() } }
        } else {
            content
        }
    }
}

/// The web's `element.focus()` of an `Input`: keep one next to the input's state and hand it to `NInput.control(_:)`.
@MainActor
public final class NInputControl {
    fileprivate var take: (() -> Void)?
    /// It was asked for before the input was there.
    fileprivate var isWaiting = false

    public init() {}

    /// Gives the input the keyboard with its text selected, at once or when it shows.
    public func focus() {
        if let take {
            take()
        } else {
            isWaiting = true
        }
    }
}

struct NInputControlled: ViewModifier {
    let control: NInputControl?
    let take: () -> Void

    func body(content: Content) -> some View {
        if let control {
            content
                .onAppear {
                    control.take = take
                    if control.isWaiting {
                        control.isWaiting = false
                        // After the first frame, as `NInputAutofocus`.
                        DispatchQueue.main.async { take() }
                    }
                }
                .onDisappear { control.take = nil }
        } else {
            content
        }
    }
}
