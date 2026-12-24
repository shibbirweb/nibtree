import NibtreeUI
import SwiftUI

extension LayoutNode {
    /// An ElementHost scenario's props, read in `LayoutNode`'s init (kept here, as that file is near the line limit).
    /// `onready` has no scenario: a picture cannot show an AppKit view, and an empty element draws nothing.
    struct ElementHostProps: Sendable {
        let label: String?
        let fill: NElementHostFill
        let surface: NElementHostSurface
        let hidden, clip, stretch: Bool
        let children: [ResolvedNode]

        @MainActor
        var view: some View {
            NElementHost(
                label: label, fill: fill, surface: surface, hidden: hidden, clip: clip, stretch: stretch
            ) {
                ScenarioChildren.content(children)
            }
        }
    }
}
