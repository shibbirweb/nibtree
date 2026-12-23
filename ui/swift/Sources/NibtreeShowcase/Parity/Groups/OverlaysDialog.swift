import NibtreeTokens
import NibtreeUI
import SwiftUI

extension OverlaysNode {
    /// A Dialog scenario's props, read in `OverlaysNode`'s init.
    struct DialogProps: Sendable {
        let open: Bool
        let title: String
        let variant: NDialogVariant
        let subtitle: String
        let icon: GMIconName?
        let iconTone: NDialogHeadIconTone
        let width: NDialogWidth?
        let urgent: Bool
        let movable: Bool
        let contentTitle: String
        let enterSubmits: Bool
        let dismissible: Bool
    }

    /// A Dialog scenario's content and slots; a slot it leaves out has no nodes.
    struct DialogSlots: Sendable {
        let children: [ResolvedNode]
        let toolbar: [ResolvedNode]
        let sidebar: [ResolvedNode]
        let footnote: [ResolvedNode]
        let actions: [ResolvedNode]

        init(_ node: ScenarioNode) {
            children = ResolvedNode.list(node.children)
            toolbar = ResolvedNode.list(node.slots?["toolbar"])
            sidebar = ResolvedNode.list(node.slots?["sidebar"])
            footnote = ResolvedNode.list(node.slots?["footnote"])
            actions = ResolvedNode.list(node.slots?["actions"])
        }
    }

    @MainActor
    static func drawDialog(_ props: DialogProps, slots: DialogSlots) -> some View {
        NDialog(
            open: .constant(props.open), title: props.title, variant: props.variant, subtitle: props.subtitle,
            icon: props.icon, iconTone: props.iconTone, width: props.width, dismissible: props.dismissible,
            urgent: props.urgent, movable: props.movable, contentTitle: props.contentTitle,
            enterSubmits: props.enterSubmits
        ) {
            slot(slots.children)
        } toolbar: {
            slot(slots.toolbar)
        } sidebar: {
            slot(slots.sidebar)
        } footnote: {
            slot(slots.footnote)
        } actions: {
            slot(slots.actions)
        }
    }

    /// The nodes, or no view at all.
    @MainActor @ViewBuilder
    private static func slot(_ nodes: [ResolvedNode]) -> some View {
        if !nodes.isEmpty {
            ScenarioChildren(nodes: nodes)
        }
    }
}
