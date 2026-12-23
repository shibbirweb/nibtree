import NibtreeUI
import SwiftUI

/// Commit with its related actions, a small one with an icon, and one whose main part is off but whose menu works.
struct SplitButtonStory: View {
    @State private var last = "nothing yet"

    private var items: [NMenuItem] {
        [command("Commit and Push"), command("Commit and Sync"), .separator, command("Commit (Amend)")]
    }

    private func command(_ label: String) -> NMenuItem {
        .command(NMenuCommand(label: label) { last = label })
    }

    var body: some View {
        NStack(gap: .md, padding: .lg, align: .start) {
            NStack(direction: .row, gap: .md, align: .center) {
                NSplitButton("Commit", items: items, menuLabel: "More commit actions") { last = "Commit" }
                NSplitButton(
                    "Commit", items: items, menuLabel: "More commit actions", variant: .default, size: .small,
                    icon: .check
                ) { last = "Commit" }
                NSplitButton(
                    "Commit", items: items, menuLabel: "More commit actions", actionDisabled: true,
                    title: "Stage a file first"
                ) { last = "Commit" }
                NSplitButton("Commit", items: items, menuLabel: "More commit actions", disabled: true) {}
            }
            NText("Ran: \(last)", tone: .dim)
        }
        .frame(width: 520, height: 240, alignment: .topLeading)
        .nibtreePopovers()
    }
}
