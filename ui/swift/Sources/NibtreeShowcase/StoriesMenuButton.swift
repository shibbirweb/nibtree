import NibtreeUI
import SwiftUI

/// A "..." button, one with words, one whose menu lines up with its right edge, one that is off, and a header's picker.
struct MenuButtonStory: View {
    @State private var last = "nothing yet"

    private var actions: [NMenuItem] {
        [command("Fetch"), command("Pull"), command("Push")]
    }

    private var branchActions: [NMenuItem] {
        [command("New Branch..."), command("Checkout...")]
    }

    private func command(_ label: String) -> NMenuItem {
        .command(NMenuCommand(label: label) { last = label })
    }

    var body: some View {
        NStack(direction: .row, gap: .md, padding: .lg, align: .center) {
            NMenuButton(items: actions, label: "Repository actions")
            NMenuButton(items: branchActions, label: "Branch", icon: .branch, text: "main")
            NMenuButton(items: actions, label: "More actions", alignEnd: true)
            NMenuButton(items: actions, label: "More actions", disabled: true)
            NMenuButton(items: branchActions, label: "Repository", icon: .folderGit, count: 3) {
                NText("storefront", truncate: true)
            }
            NText("Ran: \(last)", tone: .dim)
        }
        .frame(width: 520, height: 200, alignment: .topLeading)
        .nibtreePopovers()
    }
}
