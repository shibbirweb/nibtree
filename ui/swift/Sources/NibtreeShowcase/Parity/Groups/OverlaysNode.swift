import NibtreeUI
import SwiftUI

/// The overlay components, resolved from a scenario node.
enum OverlaysNode: Sendable {
    case toastHost(items: [NToastItem])
    case windowLayer(label: String, children: [ResolvedNode])

    init?(_ node: ScenarioNode) {
        switch node.component {
        case "ToastHost":
            self = .toastHost(items: (node.list("items") ?? []).compactMap { Self.toast($0) })
        case "WindowLayer":
            self = .windowLayer(label: node.string("label") ?? "", children: ResolvedNode.list(node.children))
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
        }
    }
}
