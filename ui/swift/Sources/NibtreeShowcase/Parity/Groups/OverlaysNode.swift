import NibtreeUI
import SwiftUI

/// The overlay components, resolved from a scenario node.
enum OverlaysNode: Sendable {
    case toastHost(items: [NToastItem])
    case windowLayer(label: String, children: [ResolvedNode])
    case popover(PopoverProps, trigger: [ResolvedNode], children: [ResolvedNode])

    struct PopoverProps: Sendable {
        let open: Bool
        let label: String
        let placement: NPopoverPlacement
        let align: NPopoverAlign
        let width: NPopoverWidth
        let padding: NPopoverPadding
        let textSize: NPopoverTextSize
        let layer: NPopoverLayer
        let autofocus: Bool
    }

    init?(_ node: ScenarioNode) {
        switch node.component {
        case "ToastHost":
            self = .toastHost(items: (node.list("items") ?? []).compactMap { Self.toast($0) })
        case "WindowLayer":
            self = .windowLayer(label: node.string("label") ?? "", children: ResolvedNode.list(node.children))
        case "Popover":
            self = .popover(
                PopoverProps(
                    open: node.flag("open"), label: node.string("label") ?? "",
                    placement: node.string("placement").flatMap(NPopoverPlacement.init(rawValue:)) ?? .below,
                    align: node.string("align").flatMap(NPopoverAlign.init(rawValue:)) ?? .start,
                    width: node.string("width").flatMap(NPopoverWidth.init(rawValue:)) ?? .auto,
                    padding: node.string("padding").flatMap(NPopoverPadding.init(rawValue:)) ?? .menu,
                    textSize: node.string("textSize").flatMap(NPopoverTextSize.init(rawValue:)) ?? .normal,
                    layer: node.string("layer").flatMap(NPopoverLayer.init(rawValue:)) ?? .anchor,
                    autofocus: node.flag("autofocus")),
                trigger: ResolvedNode.list(node.slots?["trigger"]), children: ResolvedNode.list(node.children))
        default:
            return nil
        }
    }

    /// A toast from its JSON object. JSON holds no functions, so its action's `run` does nothing.
    private static func toast(_ value: PropValue) -> NToastItem? {
        guard let item = value.record, let id = item["id"]?.numberValue else {
            return nil
        }
        let link = item["action"]?.record?["label"]?.text
        return NToastItem(
            id: Int(id), kind: item["kind"]?.text.flatMap(NToastItem.Kind.init(rawValue:)) ?? .info,
            title: item["title"]?.text ?? "", detail: item["detail"]?.text,
            action: link.map { NToastAction(label: $0, run: {}) }, source: item["source"]?.text)
    }
}

extension OverlaysNode {
    /// The component, drawn straight into `ScenarioView`'s switch: a view of its own would cost every child a node.
    @MainActor @Erased
    var view: AnyView {
        switch self {
        case .toastHost(let items):
            NToastHost(items: items, ondismiss: { _ in })
        case .windowLayer(let label, let children):
            NWindowLayer(label: label) { ScenarioChildren(nodes: children) }
        case .popover(let props, let trigger, let children):
            NPopover(
                open: .constant(props.open), label: props.label, placement: props.placement, align: props.align,
                width: props.width, padding: props.padding, textSize: props.textSize, layer: props.layer,
                autofocus: props.autofocus
            ) { _, _ in
                ScenarioChildren(nodes: trigger)
            } content: {
                ScenarioChildren(nodes: children)
            }
        }
    }
}
