import NibtreeUI

/// The split components' scenario props, read in `LayoutNode`'s init (kept here, as that file is near the line limit).
extension LayoutNode {
    struct SplitHandleProps: Sendable {
        let ratio, gutter, resetRatio: Double
        let label: String
    }

    struct ResizeHandleProps: Sendable {
        let size: Double
        let side: NPanelSide
        let preset: NPanelPreset
        let max: Double
        let min, defaultSize: Double?
        let label: String
        let inPanel: Bool
    }

    struct SplitPaneProps: Sendable {
        let direction: NSplitDirection
        let size: Double
        let sized: NSplitSized
        let preset: NPanelPreset
        let max: Double
        let label: String
        let extent: Double?
        let inPanel: Bool
    }
}
