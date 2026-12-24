import AppKit
import SwiftUI

/// A Markdown file edited like a document: the Swift side of ui/web `MarkdownEditor`
/// (docs/components/MarkdownEditor.md). The source text stays the truth: `getSource` gives it, `onedit` gets each edit
/// made here to apply to it, and `docVersion` goes up with every change of it. An edit changes only the text of the
/// blocks it is in, which keep their own spelling where it fits. A file whose Markdown cannot be kept exactly
/// (reference links, footnotes, over 600 KB) is only shown, with a notice.
///
/// Markdown typed by hand turns into what it means: `# `, `- `, `1. `, `[ ] `, `> `, three backticks, `---`,
/// `**bold**`.
/// A click on a link places the caret; Cmd+click (Ctrl+click) sends it to `onlink`. `loadImage` returns a `data:` or a
/// `file:` URL, once the image is scrolled near. Diagrams need `NMarkdownDiagrams.configure` once. `onleave` gets the
/// scroll position when it closes, to give back as `initialScroll`, and `onkeydown` returns true to keep a key.
/// The web's exported `format`, `toggleLink`, `focus` and `flush` are `.control(_:)`.
public struct NMarkdownEditor: View {
    private let label: String
    private let props: NRichEditorProps
    private var controller: NMarkdownEditorControl?
    @Environment(\.nibtreePalette) private var palette
    @State private var model = NRichEditorModel()
    @State private var turn = 0

    public init(
        label: String, docVersion: Int, getSource: @escaping () -> String, initialScroll: CGFloat,
        linkContext: @escaping () -> NLinkContext,
        loadImage: @escaping @MainActor (String) async throws -> String, isDark: @escaping () -> Bool,
        onedit: @escaping (NSourceEdit) -> Void, onlink: @escaping (NLinkTarget) -> Void,
        onleave: ((CGFloat) -> Void)? = nil, onkeydown: ((NSEvent) -> Bool)? = nil
    ) {
        self.label = label
        props = NRichEditorProps(
            docVersion: docVersion, getSource: getSource, initialScroll: initialScroll, linkContext: linkContext,
            loadImage: loadImage, isDark: isDark, onedit: onedit, onlink: onlink, onleave: onleave,
            onkeydown: onkeydown)
    }

    /// The editor with its formats and its keyboard focus in `control`.
    public func control(_ control: NMarkdownEditorControl) -> Self {
        var editor = self
        editor.controller = control
        return editor
    }

    public var body: some View {
        // Read, so a change draws this view again.
        _ = turn
        let model = model
        model.take(props)
        controller?.model = model
        return NRichEditorHost(
            label: label, notice: model.notice, onclick: { model.clicked($0) }, onkeydown: { model.key($0) },
            onscroll: { _ in model.loadNear() }
        ) {
            NRichPage(model: model, page: model.page, marks: model.marks, label: label)
        }
        .control(model.control)
        .onAppear {
            // The binding does not hold the model, which would hold itself.
            model.refresh = { [turn = $turn] in turn.wrappedValue += 1 }
            model.reload()
        }
        .onDisappear { model.leave() }
        .onChange(of: props.docVersion) { model.reload() }
        .onChange(of: palette.isDark) { model.redrawDiagrams() }
        .layoutValue(key: NStackGrows.self, value: true)
        .layoutValue(key: NStackShrinks.self, value: true)
    }
}

/// The document itself: a canvas with its words, under the view that takes the pointer and the keyboard.
private struct NRichPage: View {
    let model: NRichEditorModel
    let page: NMarkdownPage
    let marks: NMarkdownMarks
    let label: String
    @Environment(\.nibtreePalette) private var palette
    @State private var needs = NMarkdownNeeds()

    var body: some View {
        NMarkdownFrame(
            page: page, place: model.place, turned: [], report: NMarkdownReport(needs: $needs, known: needs)
        ) {
            NMarkdownCanvas(page: page, place: model.place, turned: [], marks: marks, needs: drawn)
                .accessibilityHidden(true)
            NLiveOnly { NRichSurfaceMount(model: model, label: label, palette: palette) }
                .layoutValue(key: NMarkdownPart.self, value: .touch)
        }
    }

    /// Wide blocks stay on the canvas: the surface scrolls them, so the caret can go in and out of them.
    private var drawn: NMarkdownNeeds {
        var drawn = needs
        drawn.wides = []
        return drawn
    }
}

/// The web `MarkdownEditor`'s exported functions: keep one next to the page's state and hand it to
/// `NMarkdownEditor.control(_:)`.
@MainActor
public final class NMarkdownEditorControl {
    weak var model: NRichEditorModel?

    public init() {}

    /// A toolbar format, such as bold or a heading.
    public func format(_ action: NRichAction) {
        model?.edit { $0.run(action) }
        model?.focus()
    }

    /// Links the selection to `address`, or removes the link the caret is in.
    public func toggleLink(_ address: String) {
        model?.edit { $0.toggleLink(address) }
        model?.focus()
    }

    public func focus() {
        model?.focus()
    }

    /// Writes a pending edit into the text at once, such as before saving or switching views.
    public func flush() {
        model?.flush()
    }
}
