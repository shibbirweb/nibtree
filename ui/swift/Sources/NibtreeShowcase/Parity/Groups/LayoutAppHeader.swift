import NibtreeUI
import SwiftUI

extension LayoutNode {
    /// An AppHeader scenario's props, read in `LayoutNode`'s init (kept here, as that file is near the line limit).
    struct AppHeaderProps: Sendable {
        let busy: String
        let busyTitle: String?
        let look: NAppHeaderStyle
        let tint: NProjectTint
        let windowControls: Bool
        let menuBar: [ResolvedNode]?
        let start: [ResolvedNode]
        let end: [ResolvedNode]?

        init(
            busy: String, busyTitle: String?, look: NAppHeaderStyle, tint: NProjectTint, windowControls: Bool,
            slots: [String: [ScenarioNode]]
        ) {
            self.busy = busy
            self.busyTitle = busyTitle
            self.look = look
            self.tint = tint
            self.windowControls = windowControls
            menuBar = slots["menuBar"].map { ResolvedNode.list($0) }
            start = ResolvedNode.list(slots["start"])
            end = slots["end"].map { ResolvedNode.list($0) }
        }

        @MainActor @Erased
        var view: AnyView {
            if let menuBar, let end {
                NAppHeader(
                    busy: busy, busyTitle: busyTitle, look: look, tint: tint, windowControls: windowControls,
                    menuBar: { ScenarioChildren(nodes: menuBar) }, start: { ScenarioChildren(nodes: start) },
                    end: { ScenarioChildren(nodes: end) })
            } else if let menuBar {
                NAppHeader(
                    busy: busy, busyTitle: busyTitle, look: look, tint: tint, windowControls: windowControls,
                    menuBar: { ScenarioChildren(nodes: menuBar) }, start: { ScenarioChildren(nodes: start) })
            } else if let end {
                NAppHeader(
                    busy: busy, busyTitle: busyTitle, look: look, tint: tint, windowControls: windowControls,
                    start: { ScenarioChildren(nodes: start) }, end: { ScenarioChildren(nodes: end) })
            } else {
                NAppHeader(
                    busy: busy, busyTitle: busyTitle, look: look, tint: tint, windowControls: windowControls,
                    start: { ScenarioChildren(nodes: start) })
            }
        }
    }
}
