import NibtreeUI
import SwiftUI

/// A CompletionList's props from a scenario.
struct CompletionListProps: Sendable {
    let items: [NCompletionItem]
    let selected: Int
    let label: String

    init(_ node: ScenarioNode) {
        items = (node.list("items") ?? []).compactMap(\.record).map(Self.item)
        selected = Int(node.number("selected") ?? 0)
        label = node.string("label") ?? "Completions"
    }

    private static func item(_ item: [String: PropValue]) -> NCompletionItem {
        var ranges: [Range<Int>] = []
        if case .list(let pairs) = item["ranges"] {
            for case .list(let ends) in pairs {
                let places = ends.compactMap(\.numberValue).map { Int($0) }
                if places.count == 2, places[0] <= places[1] {
                    ranges.append(places[0]..<places[1])
                }
            }
        }
        return NCompletionItem(
            item["label"]?.text ?? "", type: item["type"]?.text.flatMap(NCompletionType.init(rawValue:)),
            ranges: ranges)
    }

    @MainActor var view: some View {
        NCompletionList(items: items, selected: selected, label: label)
    }
}
