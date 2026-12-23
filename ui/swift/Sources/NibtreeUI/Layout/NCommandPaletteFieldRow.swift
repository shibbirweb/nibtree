import AppKit
import NibtreeTokens
import SwiftUI

/// A command palette's field with the caller's views at both ends, its icon and its status.
struct NCommandPaletteFieldRow<Start: View, End: View>: View {
    let look: NCommandPaletteLook
    let icon: GMIconName
    let label: String
    @Binding var query: String
    let list: NListField?
    let watch: NCommandPaletteWatch
    let start: () -> Start
    let end: () -> End
    @State private var editing = false
    @FocusState private var typing: Bool
    @Environment(\.nibtreePalette) private var palette

    init(
        look: NCommandPaletteLook, icon: GMIconName, label: String, query: Binding<String>, list: NListField?,
        watch: NCommandPaletteWatch, start: @escaping () -> Start, end: @escaping () -> End
    ) {
        self.look = look
        self.icon = icon
        self.label = label
        _query = query
        self.list = list
        self.watch = watch
        self.start = start
        self.end = end
    }

    var body: some View {
        let row = NStackLayout(axis: .horizontal, spacing: GMSpace.s4, align: .center, justify: .start)
        NCommandPaletteField(look: look) {
            row { start() }.layoutValue(key: NCommandPaletteFieldPart.self, value: .start)
            NIcon(icon, size: .normal).layoutValue(key: NCommandPaletteFieldPart.self, value: .icon)
            if editing {
                input.layoutValue(key: NCommandPaletteFieldPart.self, value: .query)
            } else {
                NCommandPaletteQuery(look: look, query: query)
                    .layoutValue(key: NCommandPaletteFieldPart.self, value: .query)
            }
            if let status = look.status {
                NTextCanvas(spec: status)
                    .accessibilityLabel(status.text)
                    .layoutValue(key: NCommandPaletteFieldPart.self, value: .status)
            }
            row { end() }.layoutValue(key: NCommandPaletteFieldPart.self, value: .end)
        }
        .onAppear {
            // After the first frame: a picture drawn at once (ImageRenderer cannot draw an AppKit field) keeps the
            // canvas's text.
            DispatchQueue.main.async { editing = true }
        }
    }

    private var input: some View {
        let (watch, list) = (watch, list)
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
                (NSApp.keyWindow?.firstResponder as? NSTextView)?.moveToEndOfDocument(nil)
            }
        }
        .onChange(of: typing) { _, now in watch.typing = now }
    }
}
