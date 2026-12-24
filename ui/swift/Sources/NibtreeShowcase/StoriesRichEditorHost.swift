import AppKit
import NibtreeUI
import SwiftUI

/// A text view as the "app's" editor in the page, and a document that is a SwiftUI view beside it.
struct RichEditorHostStory: View {
    private static let readme = """
        # Storefront

        A small shop that runs on **Svelte** and `Rust`. See the [guide](https://example.com).

        - Scroll this page with the keys
        - Click in it, and the line above counts

        ## Setup

        Install it, then open the folder. The page opens on its own, and stays open while you work.
        """

    @State private var page = NRichEditorHostControl()
    @State private var isReadOnly = true
    @State private var heard = "Click or type in a page"
    @State private var clicks = 0

    var body: some View {
        NStack(gap: .sm) {
            NStack(direction: .row, gap: .sm, align: .center) {
                NButton(isReadOnly ? "Hide the notice" : "Show the notice") { isReadOnly.toggle() }
                NButton("To the top") { page.scroll(to: 0) }
                NText(heard, tone: .dim)
            }
            NGrid(columns: .two) {
                NCard(label: "Rich editor") {
                    NRichEditorHost(
                        label: "Release notes",
                        notice: isReadOnly ? "This file is read-only: it is outside the repository." : "",
                        onkeydown: { event in
                            heard = "Key \(event.charactersIgnoringModifiers ?? "")"
                            return false
                        },
                        onscroll: { heard = "Scrolled to \(Int($0))" },
                        onready: { Self.mount(in: $0) }
                    )
                    .control(page)
                    .frame(height: 280)
                }
                NCard(label: "Preview") {
                    NRichEditorHost(
                        label: "README.md", variant: .preview,
                        onclick: { _ in
                            clicks += 1
                            heard = "Clicks: \(clicks)"
                        },
                        content: { NMarkdownView(source: Self.readme, label: "README.md") }
                    )
                    .frame(height: 280)
                }
            }
        }
        .frame(width: 760)
    }

    /// An editor that is as tall as its text, which makes the page grow while typing.
    private static func mount(in element: NSView) {
        let editor = NSTextView(frame: CGRect(x: 0, y: 0, width: element.bounds.width, height: 120))
        editor.autoresizingMask = [.width]
        editor.minSize = CGSize(width: 0, height: 120)
        editor.maxSize = CGSize(width: CGFloat.greatestFiniteMagnitude, height: CGFloat.greatestFiniteMagnitude)
        editor.isVerticallyResizable = true
        editor.isRichText = false
        editor.drawsBackground = false
        editor.textContainerInset = .zero
        editor.font = .systemFont(ofSize: 14)
        editor.string = "Type here. The page grows with the text, and scrolls once it is taller than the card."
        element.addSubview(editor)
    }
}
