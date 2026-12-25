import NibtreeUI
import SwiftUI

/// Keep Awake's popover from a status item, and a menu of labels only in a wider room.
struct ChoiceMenuStory: View {
    @State private var mode = "agents"
    @State private var order = "name"

    private static let modes = [
        NChoiceMenuItem(value: "off", label: "Off", description: "Let the computer sleep as usual."),
        NChoiceMenuItem(
            value: "agents", label: "While agents run", description: "Stay awake until the last agent ends."),
        NChoiceMenuItem(value: "always", label: "Always", description: "Stay awake while the app is open."),
    ]

    private static let orders = [
        NChoiceMenuItem(value: "name", label: "Name"),
        NChoiceMenuItem(value: "date", label: "Date changed"),
    ]

    var body: some View {
        NStack(direction: .row, gap: .xl, padding: .lg, align: .start) {
            NPopover(label: "Keep Awake", width: .small) { toggle, open in
                NStatusItem(
                    text: Self.modes.first { $0.value == mode }?.label ?? "", icon: .coffee, open: open,
                    action: toggle
                ) {
                    EmptyView()
                } trailing: {
                    NStatusDot(tone: mode == "off" ? .neutral : .success, size: .small)
                }
            } content: {
                NChoiceMenu(
                    title: "Keep Awake", status: mode == "off" ? "Off" : "On", choices: Self.modes, value: $mode)
            }
            NChoiceMenu(title: "Sort by", choices: Self.orders, value: $order)
                .frame(width: 180)
        }
        .frame(width: 520, height: 260, alignment: .topLeading)
    }
}
