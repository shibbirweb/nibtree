import AppKit
import NibtreeTokens
import SwiftUI

/// A find bar's field at rest: nothing to see (the bar's drawing has its box and text), but the keyboard reaches it
/// with Tab, and typing starts editing.
struct NFindBarRest: View {
    let label: String
    @Binding var text: String
    /// Whether the bar used the key.
    let onKey: (NSEvent) -> Bool
    let edit: () -> Void

    var body: some View {
        Color.clear
            .contentShape(Rectangle())
            .focusable(interactions: .edit)
            .onKeyPress(phases: .down, action: start(typing:))
            .onTapGesture(perform: edit)
            .accessibilityRepresentation { TextField(label, text: $text) }
    }

    private func start(typing press: KeyPress) -> KeyPress.Result {
        if let event = NSApp.currentEvent, event.type == .keyDown, onKey(event) {
            return .handled
        }
        guard press.modifiers.isDisjoint(with: [.command, .control]),
            NInput.startsEditing(press.characters, isReturn: false)
        else {
            return .ignored
        }
        text += press.characters
        edit()
        return .handled
    }
}

/// A find bar's field while it has the keyboard: SwiftUI's own text field in the text's place.
struct NFindBarInput: View {
    let field: NFindField
    let label: String
    /// The placeholder, when it is not the label.
    let prompt: String?
    @Binding var text: String
    let font: NTypography.FontKey
    let watch: NFindBarWatch
    /// The keyboard went elsewhere.
    let ended: () -> Void
    @FocusState private var typing: Bool
    @Environment(\.nibtreePalette) private var palette

    init(
        field: NFindField, label: String, prompt: String? = nil, text: Binding<String>, font: NTypography.FontKey,
        watch: NFindBarWatch, ended: @escaping () -> Void
    ) {
        self.field = field
        self.label = label
        self.prompt = prompt
        _text = text
        self.font = font
        self.watch = watch
        self.ended = ended
    }

    var body: some View {
        TextField(label, text: $text, prompt: Text(prompt ?? label).foregroundStyle(palette.color(.textFaint)))
            .textFieldStyle(.plain)
            .font(NTypography.font(font))
            .foregroundStyle(palette.color(.text))
            .autocorrectionDisabled()
            .focused($typing)
            .onAppear {
                typing = true
                let selecting = watch.selects
                DispatchQueue.main.async { NFindBarWatch.putCaret(selecting: selecting) }
            }
            .onChange(of: typing) { _, now in
                if now {
                    watch.start(field, in: NPopoverWatch.currentWindow)
                } else {
                    watch.stop(field)
                    ended()
                }
            }
            .onDisappear { watch.stop(field) }
    }
}
