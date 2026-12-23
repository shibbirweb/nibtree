import NibtreeUI
import SwiftUI

/// The app's menus: open one, then point at the other names or press Left and Right. The second bar has no surface.
struct MenuBarStory: View {
    @State private var last = "nothing yet"
    @State private var wordWrap = true
    @State private var minimap = false

    private var menus: [NMenuBarMenu] {
        [
            NMenuBarMenu(label: "Nibtree", items: [command("About Nibtree")], strong: true),
            NMenuBarMenu(
                label: "File",
                items: [
                    command("New File"),
                    command("Open Folder..."),
                    .separator,
                    .submenu(
                        NMenuSubmenu(label: "Open Recent", submenu: [command("nibtree"), command("website")])),
                    .separator,
                    .command(NMenuCommand(label: "Close Folder", disabled: true) {}),
                ]),
            NMenuBarMenu(label: "Edit", items: [command("Undo"), command("Redo")]),
            NMenuBarMenu(
                label: "View",
                items: [
                    .command(NMenuCommand(label: "Word Wrap", checked: wordWrap) { wordWrap.toggle() }),
                    .command(NMenuCommand(label: "Minimap", checked: minimap) { minimap.toggle() }),
                ]),
            NMenuBarMenu(label: "Help", items: [command("About Nibtree")]),
        ]
    }

    private func command(_ label: String) -> NMenuItem {
        .command(NMenuCommand(label: label) { last = label })
    }

    var body: some View {
        NStack(gap: .md) {
            NMenuBar(menus: menus)
            NText("Ran: \(last)", tone: .dim)
            NMenuBar(menus: menus, label: "Menu bar without a surface", surface: .none)
        }
        .frame(width: 520, height: 260, alignment: .topLeading)
        .nibtreePopovers()
    }
}
