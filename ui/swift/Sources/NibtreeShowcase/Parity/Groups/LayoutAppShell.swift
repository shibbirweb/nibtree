import NibtreeUI
import SwiftUI

extension LayoutNode {
    /// An AppShell scenario's props, read in `LayoutNode`'s init (kept here, as that file is near the line limit).
    struct AppShellProps: Sendable {
        let look: NAppShellStyle
        let tint: NProjectTint
        let height: NViewHeight
        let sidebarWidth, rightWidth, bottomHeight: Double?
        let sidebarLabel, rightLabel, bottomLabel: String?
        let bottomHidden: Bool
        /// The node's slots, by the web's snippet names; one that is not there is left out.
        let slots: [String: [ResolvedNode]]

        /// A slot's content, or nothing (an `if` that does not hold) when the scenario leaves it out.
        @MainActor @ViewBuilder
        private func slot(_ name: String) -> some View {
            if let nodes = slots[name] {
                ScenarioChildren(nodes: nodes)
            }
        }

        @MainActor
        var view: some View {
            NAppShell(
                look: look, tint: tint, height: height, sidebarWidth: sidebarWidth.map { .constant($0) },
                rightWidth: rightWidth.map { .constant($0) }, bottomHeight: bottomHeight.map { .constant($0) },
                sidebarLabel: sidebarLabel ?? "Resize sidebar", rightLabel: rightLabel ?? "Resize right sidebar",
                bottomLabel: bottomLabel ?? "Resize bottom panel", bottomHidden: bottomHidden,
                header: { slot("header") }, banners: { slot("banners") }, leftBar: { slot("leftBar") },
                sidebar: { slot("sidebar") }, editor: { slot("editor") }, bottom: { slot("bottom") },
                right: { slot("right") }, rightBar: { slot("rightBar") }, statusBar: { slot("statusBar") })
        }
    }
}
