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
    @FocusState private var typing: Bool
    @Environment(\.nibtreePalette) private var palette

    var body: some View {
        let (watch, list) = (watch, list)
        return TextField(label, text: $query, prompt: Text(""))
            .textFieldStyle(.plain)
            .font(NTypography.font(look.font))
            .foregroundStyle(palette.color(.text))
            .autocorrectionDisabled()
            .focused($typing)
            // As `.nibtreeListField` does, for a palette that may have no list.
            .onKeyPress(phases: [.down, .repeat]) { press in list?.core?.fieldKey?(press) ?? .ignored }
            .onAppear {
                typing = true
                watch.takeKeyboard = { typing = true }
            }
            .onChange(of: typing) { _, now in
                watch.typing = now
                if now {
                    watch.fieldIsReady()
                }
            }
    }
}
