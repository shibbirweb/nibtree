import NibtreeTokens
import NibtreeUI
import SwiftUI

/// The list components, resolved from a scenario node.
enum ListsNode: Sendable {
    /// `values` is the `item` slot drawn for each item (its `$value` text replaced).
    case bulletList(items: [String], label: String?, emptyText: String, values: [[ResolvedNode]]?)

    init?(_ node: ScenarioNode) {
        switch node.component {
        case "BulletList":
            let items = (node.list("items") ?? []).compactMap(\.text)
            let values = node.slots?["item"].map { template in
                items.map { item in ResolvedNode.list(template.map { $0.replacing("$value", with: item) }) }
            }
            self = .bulletList(
                items: items, label: node.string("label"), emptyText: node.string("emptyText") ?? "", values: values)
        default:
            return nil
        }
    }
}

extension ListsNode {
    /// The component, drawn straight into `ScenarioView`'s switch: a view of its own would cost every child a node.
    @MainActor @Erased
    var view: AnyView {
        switch self {
        case .bulletList(let items, let label, let emptyText, let values):
            if let values {
                NBulletList(items: values, label: label, emptyText: emptyText) { nodes in
                    ScenarioChildren(nodes: nodes)
                }
            } else {
                NBulletList(items: items, label: label, emptyText: emptyText)
            }
        }
    }
}
