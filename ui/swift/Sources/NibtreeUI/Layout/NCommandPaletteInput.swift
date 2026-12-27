import AppKit
import NibtreeTokens
import SwiftUI

/// A command palette's text field, in place of the text its canvas draws until the palette is on screen.
struct NCommandPaletteInput: View {
    let look: NCommandPaletteLook
    let label: String
    @Binding var query: String
    let list: NListField?
    let watch: NCommandPaletteWatch
    /// The text it opens with is selected, so that typing replaces it.
    let selects: Bool
    @FocusState private var typing: Bool
    @Environment(\.nibtreePalette) private var palette

    var body: some View {
        let (watch, list, selects) = (watch, list, selects)
        return TextField(
            label, text: $query, prompt: Text(look.placeholder).foregroundStyle(palette.color(.textFaint))
        )
        .textFieldStyle(.plain)
        .font(NTypography.font(look.font))
        .foregroundStyle(palette.color(.text))
        .autocorrectionDisabled()
        .focused($typing)
        // As `.nibtreeListField` does, for a palette that may have no list.
        .onKeyPress(phases: [.down, .repeat]) { press in list?.core?.fieldKey?(press) ?? .ignored }
        .onAppear {
            typing = true
            // AppKit selects a field's whole text when it takes the focus; the caret goes to the end instead, so
            // typing goes on after a prefix such as ">".
            DispatchQueue.main.async {
                let editor = watch.window?.firstResponder as? NSTextView
                if selects {
                    editor?.selectAll(nil)
                } else {
                    editor?.moveToEndOfDocument(nil)
                }
            }
        }
        .onChange(of: typing) { _, now in watch.typing = now }
    }
}
