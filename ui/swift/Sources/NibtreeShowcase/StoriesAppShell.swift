import NibtreeTokens
import NibtreeUI
import SwiftUI

/// A whole window in both looks: drag the panels' edges, close them with the bars' buttons, and hide the bottom panel.
struct AppShellStory: View {
    @State private var look = NAppShellStyle.flat
    @State private var left: String? = "changes"
    @State private var right: String?
    @State private var terminal = true
    @State private var sidebarWidth = 220.0
    @State private var bottomHeight = 90.0

    private var rounded: Bool { look == .rounded }

    /// A bar's open panel: pressing its button again closes it.
    private func toggling(_ panel: Binding<String?>) -> Binding<String?> {
        Binding(
            get: { panel.wrappedValue },
            set: { panel.wrappedValue = $0 == panel.wrappedValue ? nil : $0 })
    }

    var body: some View {
        NStack(gap: .sm) {
            NStack(direction: .row, gap: .lg, align: .center) {
                NSegmented(
                    options: [
                        NSegmentedOption(value: NAppShellStyle.flat, label: "Flat"),
                        NSegmentedOption(value: NAppShellStyle.rounded, label: "Rounded"),
                    ], value: $look, label: "Look")
                NSwitch(checked: $terminal, label: "Terminal")
                NText("Terminal")
                NText("Sidebar \(Int(sidebarWidth)), bottom \(Int(bottomHeight))", tone: .dim)
            }
            shell
        }
        .frame(width: 860)
    }

    private var shell: some View {
        NAppShell(
            look: look, tint: .blue, height: .large, sidebarWidth: $sidebarWidth, bottomHeight: $bottomHeight,
            bottomHidden: !terminal,
            header: {
                NAppHeader(look: rounded ? .rounded : .flat, tint: .blue) {
                    NText("storefront", weight: .semibold)
                }
            },
            banners: {
                NNotice("Merging feature into main", tone: .danger, variant: .banner)
            },
            leftBar: {
                NActivityBar(
                    entries: [
                        .item(NActivityItem(id: "changes", icon: .gitCompare, label: "Changes")),
                        .item(NActivityItem(id: "log", icon: .history, label: "Log")),
                    ], active: toggling($left), label: "Left panels")
            },
            sidebar: {
                if let left {
                    NEmptyState(title: "Sidebar", hint: left)
                }
            },
            editor: { NEmptyState(title: "Editor", hint: "Keeps at least 360 points") },
            bottom: { NEmptyState(title: "Terminal") },
            right: {
                if let right {
                    NEmptyState(title: "Right panel", hint: right)
                }
            },
            rightBar: {
                NActivityBar(
                    entries: [.item(NActivityItem(id: "branches", icon: .branch, label: "Branches"))],
                    active: toggling($right), label: "Right panels", side: .right)
            },
            statusBar: {
                NStatusBar(look: rounded ? .rounded : .flat) {
                    NStatusItem(text: "main", icon: .branch)
                } end: {
                    NStatusItem(text: "214 MB", variant: .quiet)
                }
            })
    }
}
