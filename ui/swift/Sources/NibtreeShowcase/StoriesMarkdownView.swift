import NibtreeUI
import SwiftUI

/// A README whose task boxes and link answer clicks, a wide block that scrolls, and release notes under it.
struct MarkdownViewStory: View {
    private static let notes = """
        ### Added

        - Search in Settings
        - Release notes with `code` and [links](https://example.com)
        """

    @State private var source = """
        # Storefront

        A small shop that runs on **Svelte** and `Rust`. See the [guide](https://example.com).

        ## Tasks

        - [x] Cart
        - [ ] Checkout

        > Ship the beta before Friday.

        | Branch | State |
        | --- | --- |
        | main | clean |
        | feat/cart | 2 ahead |

        ```ts
        export const total = (items: number[]) => items.reduce((sum, item) => sum + item, 0);
        ```

        <details><summary>More</summary>

        Hidden until the triangle is clicked.

        </details>
        """
    @State private var clicked = "Click a task box or the link"

    var body: some View {
        NStack(gap: .md) {
            NText(clicked, tone: .dim)
            NMarkdownView(source: source, label: "README.md", onToggle: { toggle($0) }) { clicked = "Open \($0)" }
            NDivider()
            NMarkdownView(source: Self.notes, label: "Release notes", variant: .notes)
        }
        .frame(width: 520)
    }

    private func toggle(_ line: Int) {
        var lines = source.components(separatedBy: "\n")
        let isDone = lines[line].contains("[x]")
        lines[line] = lines[line].replacingOccurrences(of: isDone ? "[x]" : "[ ]", with: isDone ? "[ ]" : "[x]")
        source = lines.joined(separator: "\n")
        clicked = "Toggled line \(line + 1)"
    }
}
