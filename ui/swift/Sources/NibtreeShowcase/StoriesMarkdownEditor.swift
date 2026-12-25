import AppKit
import NibtreeUI
import SwiftUI

/// A rich editor with a few of the toolbar's formats and its source beside it, and a file it only shows.
struct MarkdownEditorStory: View {
    private static let notes = """
        ---
        title: Notes
        ---

        # Release notes

        Type here. **Bold**, *italic* and `code` work, and so do [links](https://example.com).

        - [x] Cart
        - [ ] Checkout

        * Lists with stars keep them
        * And __bold__ with lines keeps those

        | Branch | State |
        | :--- | ---: |
        | main | clean |
        | feat/cart | 2 ahead |

        ```ts
        export const total = (items: number[]) => items.reduce((sum, item) => sum + item, 0) * (1 + taxRate);
        ```

        > Ship the beta before Friday.

        A <kbd>Cmd</kbd> key, and ![a badge](https://example.com/badge.svg) that is not loaded.

        ---
        """
    private static let references = "See [the docs][docs].\n\n[docs]: https://example.com\n"

    private struct NoFiles: LocalizedError {
        var errorDescription: String? { "No files in the showcase" }
    }

    @State private var source = MarkdownEditorStory.notes
    @State private var docVersion = 0
    @State private var scroll: CGFloat = 0
    @State private var editor = NMarkdownEditorControl()
    @State private var isReadOnly = false
    @State private var said = "Edit the text, or Cmd+click the link"
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        NStack(gap: .sm) {
            NStack(direction: .row, gap: .sm, align: .center) {
                NButton("Bold") { editor.format(.bold) }
                NButton("Heading") { editor.format(.heading2) }
                NButton("Tasks") { editor.format(.task) }
                NButton("Table") { editor.format(.table) }
                NButton("Link") { editor.toggleLink("https://example.com") }
                NButton("Reset") { reset() }
                NSwitch(checked: $isReadOnly, label: "A file with reference links")
                NText("A file with reference links")
            }
            NText(said, tone: .dim)
            NGrid(columns: .two) {
                NCard(label: "Rich editor") {
                    if isReadOnly {
                        view("Guide", { Self.references })
                    } else {
                        view("Release notes", { source })
                    }
                }
                NCard(label: "Source") {
                    NCodeBlock(text: source, maxHeight: .large)
                }
            }
        }
    }

    private func view(_ label: String, _ getSource: @escaping () -> String) -> some View {
        NMarkdownEditor(
            label: label, docVersion: docVersion, getSource: getSource, initialScroll: scroll,
            linkContext: { NLinkContext(documentPath: "/demo/NOTES.md", rootPath: "/demo") { _ in false } },
            loadImage: { _ in throw NoFiles() }, isDark: { scheme == .dark }, onedit: { apply($0) },
            onlink: { open($0) }, onleave: { scroll = $0 }
        )
        .control(editor)
        .frame(height: 360)
    }

    private func reset() {
        source = Self.notes
        docVersion += 1
    }

    private func apply(_ edit: NSourceEdit) {
        source = edit.applied(to: source)
        docVersion += 1
        said = "\(source.count) characters in the source"
    }

    private func open(_ target: NLinkTarget) {
        switch target {
        case .external(let url): said = "Open \(url)"
        case .file(let filePath, _): said = "Open \(filePath)"
        case .anchor, .blocked: said = "Nothing to open"
        }
    }
}
