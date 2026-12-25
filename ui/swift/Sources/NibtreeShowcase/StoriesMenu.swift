import NibtreeUI
import SwiftUI

/// The File menu where the line is clicked, with a submenu, a disabled item and check items.
struct MenuStory: View {
    @State private var last = "nothing yet"
    @State private var spot: CGPoint?
    @State private var wrap = true

    private static let room = "menu-story"

    private var items: [NMenuItem] {
        [
            command("Open", hint: "⌘↓"),
            command("Open to the Side"),
            .separator,
            .submenu(NMenuSubmenu(label: "Copy", submenu: [command("Path"), command("Relative Path")])),
            .command(NMenuCommand(label: "Word Wrap", checked: wrap) { wrap.toggle() }),
            .command(NMenuCommand(label: "Rename...", disabled: true) {}),
            .separator,
            .command(NMenuCommand(label: "Delete", danger: true) { last = "Delete" }),
        ]
    }

    private func command(_ label: String, hint: String? = nil) -> NMenuItem {
        .command(NMenuCommand(label: label, hint: hint) { last = label })
    }

    var body: some View {
        NStack(gap: .sm, padding: .lg, align: .start) {
            NText("Click this line to open the menu.", tone: .dim)
                .contentShape(Rectangle())
                .onTapGesture(coordinateSpace: .named(Self.room)) { spot = $0 }
            NText("Ran: \(last)")
        }
        .frame(width: 520, height: 320, alignment: .topLeading)
        .coordinateSpace(.named(Self.room))
        .overlay {
            if let spot {
                NMenu(items: items, x: spot.x, y: spot.y, label: "File", onclose: { _, _ in self.spot = nil })
            }
        }
    }
}
