import NibtreeTokens
import NibtreeUI
import SwiftUI

/// The window's header in both looks, with a project's color and with a menu row. Make the story narrower to see the
/// pickers shorten; the last header's empty space moves this window.
struct AppHeaderStory: View {
    @State private var busy = true
    @State private var narrow = false

    private func picker(_ name: String, icon: GMIconName, strong: Bool = false) -> some View {
        NButton(variant: .ghost, icon: icon, trailingIcon: .chevronDown) {
        } label: {
            NText(name, weight: strong ? .semibold : nil, truncate: true)
        }
    }

    private var menus: [NMenuBarMenu] {
        [
            NMenuBarMenu(label: "File", items: [.command(NMenuCommand(label: "Open Folder...") {})]),
            NMenuBarMenu(label: "View", items: [.command(NMenuCommand(label: "Word Wrap", checked: true) {})]),
        ]
    }

    var body: some View {
        NStack(gap: .lg) {
            NStack(direction: .row, gap: .sm, align: .center) {
                NSwitch(checked: $busy, label: "Busy")
                NText("Busy")
                NSwitch(checked: $narrow, label: "Narrow")
                NText("Narrow")
            }
            NAppHeader(busy: busy ? "Fetching origin..." : "") {
                NStack(direction: .row, gap: .xxs) {
                    NIconButton(icon: .arrowLeft, label: "Go back", iconSize: .regular) {}
                    NIconButton(icon: .arrowRight, label: "Go forward", iconSize: .regular, disabled: true) {}
                }
                NDivider(direction: .vertical)
                picker("storefront", icon: .folder, strong: true)
                NText("/", tone: .faint)
                picker("feature/queue-email", icon: .branch)
            } end: {
                NIconButton(icon: .settings, label: "Settings", iconSize: .regular) {}
            }
            NAppHeader(look: .rounded) { picker("storefront", icon: .folder, strong: true) }
            NAppHeader(
                tint: .cyan, menuBar: { NMenuBar(menus: menus, surface: .none) },
                start: { picker("browser-demo", icon: .folder, strong: true) })
            NAppHeader(tint: .red, windowControls: true) { picker("nibtree", icon: .folder, strong: true) }
        }
        .frame(width: narrow ? 360 : 640, height: 320, alignment: .topLeading)
        .nibtreePopovers()
    }
}
