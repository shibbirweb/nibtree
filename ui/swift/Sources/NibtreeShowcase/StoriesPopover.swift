import NibtreeUI
import SwiftUI

/// The AI usage panel under its button, and Commit Options over a narrow list that scrolls: the panel is not cut off.
struct PopoverStory: View {
    @State private var author = ""
    @State private var signOff = true

    private static let files = (1...12).map { "src/file\($0).ts" }

    var body: some View {
        NStack(direction: .row, gap: .xl, padding: .lg, align: .start) {
            usage
            NStack(gap: .sm, scroll: .y, surface: .editor) {
                options
                ForEach(Self.files, id: \.self) { NText($0) }
            }
            .frame(width: 140, height: 200)
        }
        .frame(width: 520, height: 320, alignment: .topLeading)
        .nibtreePopovers()
    }

    private var usage: some View {
        NPopover(label: "AI usage details", width: .small) { toggle, open in
            NIconButton(icon: .bot, name: "AI usage", active: open, action: toggle) { NText("42%") }
        } content: {
            NStack(gap: .sm, padding: .sm) {
                NText("Claude Code", weight: .semibold)
                NStack(gap: .xs) {
                    NStack(direction: .row, justify: .between) {
                        NText("5-hour", size: .small)
                        NText("42%", size: .small)
                    }
                    NProgressBar(value: 0.42, label: "5-hour limit")
                }
            }
        }
    }

    private var options: some View {
        NPopover(
            label: "Commit Options", align: .end, width: .medium, padding: .form, layer: .window, autofocus: true
        ) { toggle, _ in
            NButton("Options", size: .small, icon: .settings, action: toggle)
        } content: {
            NText("Commit Options", weight: .semibold)
            NField(label: "Author") {
                NInput(value: $author, placeholder: "Name <name@example.com>", label: "Author")
            }
            NCheckbox(checked: $signOff, label: "Sign off the commit")
        }
    }
}
