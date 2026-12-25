import NibtreeUI
import SwiftUI

/// Run's script runs: select one, close it, right-click it. The narrow strip scrolls sideways.
struct SessionTabsStory: View {
    @State private var sessions = [
        NSession(key: "dev", name: "bun run dev", icon: .play, tone: .success),
        NSession(key: "test", name: "bun run test", icon: .check, tone: .success),
        NSession(key: "build", name: "cargo build --release", icon: .alert, tone: .danger, title: "Exit code 101"),
        NSession(key: "lint", name: "bun run lint", icon: .stop, tone: .dim),
    ]
    @State private var value: String? = "dev"
    @State private var event = "Nothing yet"

    var body: some View {
        NStack(gap: .md) {
            strip
            strip.frame(width: 280)
            NText("Selected: \(value ?? "none"). \(event)", tone: .dim)
        }
        .frame(width: 640)
    }

    private var strip: some View {
        NSessionTabs(
            sessions: sessions, value: $value, label: "Runs",
            onClose: { closed in sessions.removeAll { $0.key == closed } },
            onContextMenu: { key, spot in event = "Right click on \(key) at \(Int(spot.x)), \(Int(spot.y))" })
    }
}
