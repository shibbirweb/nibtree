import AppKit
import NibtreeTokens
import SwiftUI

/// The box of a find bar's field: nothing to see (the bar's drawing has it), but a press in it, or Tab, starts typing.
struct NFindBarRest: View {
    let label: String
    let text: Binding<String>
    let isUsed: Bool
    /// The text's left edge in the box.
    let textLeft: CGFloat
    let take: (NInputStart) -> Void

    var body: some View {
        spoken.modifier(
            NInputRest(isUsed: isUsed) { start in
                guard case .points(let from, let to) = start else {
                    take(start)
                    return
                }
                take(
                    .points(
                        from: CGPoint(x: from.x - textLeft, y: from.y), to: CGPoint(x: to.x - textLeft, y: to.y)))
            })
    }

    /// The field for VoiceOver until its text field speaks for itself.
    private var spoken: some View {
        Color.clear
            .contentShape(Rectangle())
            .overlay {
                if !isUsed {
                    Color.clear.accessibilityRepresentation { TextField(label, text: text) }
                }
            }
    }
}

/// The text field of a find bar's used field, in the text's place. While it has the keyboard, `watch` hears its keys.
struct NFindBarInput: View {
    let field: NFindField
    let hand: NInputHand
    let label: String
    let placeholder: String
    let text: Binding<String>
    let font: NTypography.FontKey
    let line: NLineBox
    let watch: NFindBarWatch
    let onFocus: (Bool) -> Void

    var body: some View {
        NInputBox(
            hand: hand, text: text, font: font, line: line, label: label, placeholder: placeholder,
            onFocus: { focus in
                if focus {
                    watch.start(field, in: hand.editor?.window)
                } else {
                    watch.stop(field)
                }
                onFocus(focus)
            }
        )
        .onDisappear { watch.stop(field) }
    }
}
