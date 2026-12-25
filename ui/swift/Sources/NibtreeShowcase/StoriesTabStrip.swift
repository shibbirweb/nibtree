import NibtreeUI
import SwiftUI

/// Every kind of tab in every layout and look: drag them, close them, unpin the log, keep the preview.
struct TabStripStory: View {
    private static let start: [NEditorTabData] =
        [
            NEditorTabData(id: "cart", label: "cart.ts", icon: .file, dirty: true),
            NEditorTabData(id: "readme", label: "README.md", icon: .file, preview: true),
            NEditorTabData(id: "diff", label: "app.css", icon: .gitCompare, hint: "Diff", fixed: true),
            NEditorTabData(id: "commit", label: "a1b2c3d4", icon: .commit, mono: true),
            NEditorTabData(id: "log", label: "Log", icon: .history, pinned: true),
        ]
        + ["api.ts", "tax.ts", "orders.ts", "styles.css", "index.html", "package.json"].map {
            NEditorTabData(id: $0, label: $0, icon: .file)
        }

    @State private var tabs = Self.start
    @State private var active: String? = "cart"
    @State private var focused = true
    @State private var layout = NEditorTabLayout.scroll
    @State private var look = NEditorTabLookStyle.flat
    @State private var event = "Nothing yet"

    var body: some View {
        NStack(gap: .sm) {
            NSegmented(
                options: [
                    NSegmentedOption(value: NEditorTabLayout.scroll, label: "Scroll"),
                    NSegmentedOption(value: NEditorTabLayout.wrap, label: "Wrap"),
                    NSegmentedOption(value: NEditorTabLayout.single, label: "Single"),
                ], value: $layout, label: "Layout")
            NSegmented(
                options: [
                    NSegmentedOption(value: NEditorTabLookStyle.flat, label: "Flat"),
                    NSegmentedOption(value: NEditorTabLookStyle.rounded, label: "Rounded"),
                ], value: $look, label: "Look")
            strip
            NStack(direction: .row, gap: .sm, align: .center) {
                NIconButton(icon: .eye, label: "Toggle focus", active: !focused) { focused.toggle() }
                NText("Active: \(active ?? "none"). \(event)", tone: .dim)
            }
        }
        .frame(width: 640)
    }

    private var strip: some View {
        NTabStrip(
            tabs: layout == .single ? Array(tabs.prefix(1)) : tabs, active: $active, label: "Editor tabs",
            focused: focused, layout: layout, look: look, doubleAction: { change($0, preview: false) },
            onClose: { closed in tabs.removeAll { $0.id == closed } }, onUnpin: { change($0, pinned: false) },
            onContextMenu: { tabId, spot in event = "Right click on \(tabId) at \(Int(spot.x)), \(Int(spot.y))" },
            onNew: { spot in event = "New tab menu at \(Int(spot.x)), \(Int(spot.y))" },
            onReorder: { from, to in tabs = NReorder.movedItems(tabs, from: from, to: to) })
    }

    private func change(_ tabId: String, preview: Bool? = nil, pinned: Bool? = nil) {
        tabs = tabs.map { tab in
            guard tab.id == tabId else {
                return tab
            }
            return NEditorTabData(
                id: tab.id, label: tab.label, icon: tab.icon, iconTone: tab.iconTone, hint: tab.hint, title: tab.title,
                preview: preview ?? tab.preview, dirty: tab.dirty, pinned: pinned ?? tab.pinned, mono: tab.mono,
                fixed: tab.fixed)
        }
    }
}
