import AppKit
import SwiftUI

/// The live preview of a Markdown file beside (or instead of) its source editor: the Swift side of ui/web
/// `MarkdownPreview` (docs/components/MarkdownPreview.md). Highlighted code, mermaid diagrams, local images and task
/// boxes in an `NRichEditorHost`. Renders wait for a pause in typing and happen only while `visible`; `docVersion`
/// goes up with every edit, and `getSource` is read only when a render runs.
///
/// A link inside the page scrolls to its heading; any other one goes to `onlink`, and a task box asks `ontoggletask` to
/// edit its source line (0-based). With `syncScroll` the page and `view` scroll together; otherwise it opens at
/// `initialLine`, and `onleave` gets the line at its top when it closes.
///
/// `loadParser` gives the grammar for a code block's file extension, such as `NCodeParser.known`: grammars are built in
/// here, so there is no loading line. `loadImage` returns a `data:` or a `file:` URL, once the image is scrolled near.
/// Diagrams need `NMarkdownDiagrams.configure` once. `onkeydown` returns true to keep a key from the app. The web's
/// exported `scrollToLine` and `topLine` are `.control(_:)`.
public struct NMarkdownPreview: View {
    private let label: String
    private let props: NMarkdownPreviewProps
    private let ontoggletask: (Int) -> Void
    private let onkeydown: ((NSEvent) -> Bool)?
    private var controller: NMarkdownPreviewControl?
    @Environment(\.nibtreePalette) private var palette
    @State private var model = NMarkdownPreviewModel()
    @State private var turn = 0

    public init(
        label: String, docVersion: Int, getSource: @escaping () -> String, view: (any NMarkdownSourceView)?,
        visible: Bool, syncScroll: Bool, initialLine: Int, highlighting: Bool,
        loadParser: @escaping (String) -> NCodeParser?, linkContext: @escaping () -> NLinkContext,
        loadImage: @escaping @MainActor (String) async throws -> String, isDark: @escaping () -> Bool,
        onlink: @escaping (NLinkTarget) -> Void, ontoggletask: @escaping (Int) -> Void,
        onleave: ((Double) -> Void)? = nil, onkeydown: ((NSEvent) -> Bool)? = nil
    ) {
        self.label = label
        self.ontoggletask = ontoggletask
        self.onkeydown = onkeydown
        props = NMarkdownPreviewProps(
            docVersion: docVersion, getSource: getSource, view: view, visible: visible, syncScroll: syncScroll,
            initialLine: initialLine, highlighting: highlighting, loadParser: loadParser, linkContext: linkContext,
            loadImage: loadImage, isDark: isDark, onlink: onlink, onleave: onleave)
    }

    /// The preview with its scrolling in `control`.
    public func control(_ control: NMarkdownPreviewControl) -> Self {
        var preview = self
        preview.controller = control
        return preview
    }

    public var body: some View {
        // Read, so a page rendered later draws this view again.
        _ = turn
        let model = model
        let page = model.page(for: props)
        controller?.model = model
        return NRichEditorHost(
            label: label, variant: .preview, onkeydown: onkeydown, onscroll: { _ in model.scrolled() }
        ) {
            // An empty file, or one not on screen yet, is only the host's page.
            if !page.boxes.isEmpty {
                NMarkdownView(
                    page: page, version: model.version, label: label, place: model.place, onToggle: ontoggletask,
                    onLink: { model.follow($0) })
            }
        }
        .control(model.control)
        .onAppear {
            // The binding does not hold the model, which would hold itself.
            model.refresh = { [turn = $turn] in turn.wrappedValue += 1 }
            model.listen()
        }
        .onDisappear { model.leave() }
        // One watch on all of them: each costs as much as the page's canvas.
        .onChange(of: NMarkdownPreviewWatched(props, isDark: palette.isDark)) { before, now in
            if now.docVersion != before.docVersion || now.visible != before.visible {
                model.edited()
            }
            if now.syncScroll != before.syncScroll || now.view != before.view {
                model.listen()
            }
            if now.isDark != before.isDark {
                model.redrawDiagrams()
            }
        }
        .layoutValue(key: NStackGrows.self, value: true)
        .layoutValue(key: NStackShrinks.self, value: true)
    }
}

/// What a preview acts on when it changes.
private struct NMarkdownPreviewWatched: Equatable {
    let docVersion: Int
    let visible, syncScroll, isDark: Bool
    let view: ObjectIdentifier?

    init(_ props: NMarkdownPreviewProps, isDark: Bool) {
        docVersion = props.docVersion
        visible = props.visible
        syncScroll = props.syncScroll
        view = props.view.map { ObjectIdentifier($0) }
        self.isDark = isDark
    }
}

/// The web `MarkdownPreview`'s exported functions: keep one next to the page's state and hand it to
/// `NMarkdownPreview.control(_:)`.
@MainActor
public final class NMarkdownPreviewControl {
    weak var model: NMarkdownPreviewModel?

    public init() {}

    /// Shows a 0-based source line at the top of the preview.
    public func scroll(toLine line: Int) {
        model?.scroll(toLine: line)
    }

    /// The (fractional) source line at the top of the preview.
    public var topLine: Double { model?.topLine ?? 0 }
}
