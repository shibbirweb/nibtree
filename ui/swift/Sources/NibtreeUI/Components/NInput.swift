import AppKit
import NibtreeTokens
import SwiftUI

/// A single-line text field: the Swift side of ui/web `Input` (docs/components/Input.md). `invalid` draws a red
/// border (pair it with `NField` for the message), `mono` is for hashes and paths. One canvas draws the box and the
/// text (or the placeholder), and that is all an input costs that nobody used. From the first press or Tab on it has an
/// AppKit text field for the text being typed (`NInputBox`), which stays: a dialog, popover or menu over it gives the
/// keyboard back with the selection. Return does nothing in it; in an `NDialog` with `enterSubmits` it submits.
/// `autofocus` gives it the keyboard when it shows. `type`, `suggestions` and the other HTML attributes follow with the
/// screens that use them.
public struct NInput: View {
    @Binding private var value: String
    private let look: NInputLook
    private let autofocus: Bool
    private var onKey: ((NInputKey) -> Bool)?
    /// What is selected when it first gets the keyboard without a press.
    private var start = NInputStart.all
    private var controller: NInputControl?
    @State private var use = NInputUse()

    public init(
        value: Binding<String>, invalid: Bool = false, mono: Bool = false, width: NControlWidth = .auto,
        placeholder: String = "", disabled: Bool = false, label: String? = nil, autofocus: Bool = false
    ) {
        _value = value
        self.autofocus = autofocus
        look = NInputLook(
            invalid: invalid, mono: mono, width: width, placeholder: placeholder, disabled: disabled, label: label)
    }

    /// The input with an owner that hears its keys first (`NPickList`): true keeps a key from the text.
    func keys(_ onKey: @escaping (NInputKey) -> Bool) -> NInput {
        var input = self
        input.onKey = onKey
        return input
    }

    /// Selects a part of the text (UTF-16 units), not all of it, when a dialog or Tab first gives it the keyboard: a
    /// file's name without its extension.
    public func selecting(_ part: Range<Int>?) -> NInput {
        var input = self
        input.start = part.map { .range($0) } ?? .all
        return input
    }

    /// The input with its `focus()` in `control`, for a view that gives it the keyboard later.
    public func control(_ control: NInputControl) -> NInput {
        var input = self
        input.controller = control
        return input
    }

    public var body: some View {
        let look = look
        let hand = look.disabled ? nil : use.hand
        // An autofocused input draws its focus at once; the text field takes over after the first frame.
        let isLit = !look.disabled && (use.isLit || (autofocus && hand == nil))
        NInputFrame(look: look) {
            NInputFace(
                look: look, value: hand == nil ? value : use.drawn(value), focused: isLit,
                spoken: hand == nil ? $value : nil)
            if let hand {
                NInputBox(
                    hand: hand, text: $value, font: look.font, line: look.line, label: look.label ?? look.placeholder,
                    placeholder: look.placeholder, inset: NInputLook.border + GMInputTokens.paddingX,
                    onFocus: { use.heard(focus: $0) }, onKey: onKey)
            }
        }
        // `width: 100%` fills a column even where the column keeps its children at their own width.
        .layoutValue(key: NStackAlignSelf.self, value: look.width == .fill ? .stretch : nil)
        .opacity(look.disabled ? NInputLook.disabledOpacity : 1)
        .modifier(NInputRest(isUsed: hand != nil, isEnabled: !look.disabled) { $use.take($0 == .all ? start : $0) })
        .modifier(NInputAutofocus(isOn: autofocus && !look.disabled) { $use.take(start) })
        .modifier(NInputControlled(control: look.disabled ? nil : controller) { $use.take(start) })
    }
}
