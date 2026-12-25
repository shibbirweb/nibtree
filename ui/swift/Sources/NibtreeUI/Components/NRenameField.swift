import AppKit
import NibtreeTokens
import SwiftUI

/// A name being edited in place, such as a terminal's: a small field with an accent border that takes Return to keep
/// the name and Escape to cancel: the Swift side of ui/web `RenameField` (docs/components/RenameField.md). `invalid`
/// (a name already taken) turns the border red. It takes the focus when it appears, with the whole name selected;
/// Return, Escape and leaving the field each end the rename, and only the first one counts: `onRename` gets the
/// trimmed name, or nil for a cancel or an empty name. In a row it grows into the room left, like the web's `flex: 1`.
/// One canvas draws the field's first look, the name all selected as the web's `select()` shows it; once the view is
/// on screen SwiftUI's own text field takes the text's place (AppKit selects a field's whole text when it takes the
/// focus). A text field in every first frame cost four times the web's.
public struct NRenameField: View {
    private let look: NRenameFieldLook
    private let label: String
    private let onRename: (String?) -> Void
    private let onInput: ((String) -> Void)?
    @State private var text: String
    @State private var done = false
    @State private var live = false
    @FocusState private var focused: Bool

    public init(
        value: String, label: String = "New name", invalid: Bool = false, onRename: @escaping (String?) -> Void,
        onInput: ((String) -> Void)? = nil
    ) {
        look = NRenameFieldLook(value: value, invalid: invalid)
        _text = State(initialValue: value)
        self.label = label
        self.onRename = onRename
        self.onInput = onInput
    }

    /// The field in a tree row: the row's own look, with the first `selected` UTF-16 units of the name selected (a
    /// file's name up to its extension).
    init(treeName: String, selected: Int, onRename: @escaping (String?) -> Void) {
        look = NRenameFieldLook(value: treeName, invalid: false, style: .treeRow, selected: selected)
        _text = State(initialValue: treeName)
        label = "New name"
        self.onRename = onRename
        onInput = nil
    }

    private func finish(_ name: String?) {
        guard !done else {
            return
        }
        done = true
        onRename(Self.kept(name))
    }

    /// The name a rename keeps: trimmed, or nil for a cancel or a name of only spaces.
    static func kept(_ name: String?) -> String? {
        let trimmed = name?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return trimmed.isEmpty ? nil : trimmed
    }

    public var body: some View {
        let look = look
        NRenameFieldFrame(look: look) {
            Canvas(opaque: false, rendersAsynchronously: false) { context, size in
                MainActor.assumeIsolated {
                    let palette = context.environment.nibtreePalette
                    let scale = max(1, context.environment.displayScale)
                    let dark = palette.isDark
                    context.withCGContext { cg in
                        look.draw(size: size, palette: palette, scale: scale, text: !live, dark: dark, in: cg)
                    }
                }
            }
            if live {
                TextField(label, text: $text)
                    .textFieldStyle(.plain)
                    .font(NTypography.font(look.font))
                    .focused($focused)
                    .onAppear { focused = true }
                    .onChange(of: text) { _, now in onInput?(now) }
                    .onChange(of: focused) { _, now in
                        if !now {
                            finish(text)
                        }
                    }
                    .onSubmit { finish(text) }
                    .onExitCommand { finish(nil) }
                    .background {
                        if let selected = look.selected {
                            NRenameSelection(name: look.spec.text, length: selected)
                        }
                    }
            }
        }
        .layoutValue(key: NStackGrows.self, value: true)
        .onAppear {
            // After the first frame: a picture drawn at once (ImageRenderer cannot draw an AppKit field) keeps the
            // canvas's look.
            DispatchQueue.main.async { live = true }
        }
        .accessibilityElement(children: live ? .contain : .ignore)
        .accessibilityLabel(label)
        .accessibilityValue(text)
    }
}
