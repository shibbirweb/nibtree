import NibtreeUI
import SwiftUI

extension LayoutNode {
    /// A SplitGrid scenario's props, read in `LayoutNode`'s init (kept here, as that file is near the line limit).
    struct SplitGridProps: Sendable {
        /// A group with its content: the node's slot named after its id.
        struct Cell: NGridGroup, Sendable {
            let id: String
            let rect: NGridRect
            let content: [ResolvedNode]
        }

        let cells: [Cell]
        let splitters: [NGridSplitter]
        /// What each splitter draws, by its id: the slot of that name.
        let handles: [String: [ResolvedNode]]
        let look: NSplitGridStyle
        let focused: String?

        static func cells(_ node: ScenarioNode) -> [Cell] {
            (node.list("groups") ?? []).compactMap { entry in
                guard let group = entry.record, let groupId = group["id"]?.text else {
                    return nil
                }
                return Cell(id: groupId, rect: rect(group["rect"]), content: ResolvedNode.list(node.slots?[groupId]))
            }
        }

        static func splitters(_ node: ScenarioNode) -> [NGridSplitter] {
            (node.list("splitters") ?? []).compactMap { entry in
                guard let line = entry.record, let splitterId = line["id"]?.text else {
                    return nil
                }
                return NGridSplitter(
                    id: splitterId, direction: line["direction"]?.text.flatMap(NGridDirection.init) ?? .right,
                    rect: rect(line["rect"]), ratio: line["ratio"]?.numberValue ?? 0.5)
            }
        }

        private static func rect(_ value: PropValue?) -> NGridRect {
            let sides = value?.record ?? [:]
            return NGridRect(
                x: sides["x"]?.numberValue ?? 0, y: sides["y"]?.numberValue ?? 0,
                width: sides["width"]?.numberValue ?? 1, height: sides["height"]?.numberValue ?? 1)
        }

        static func handles(_ node: ScenarioNode) -> [String: [ResolvedNode]] {
            let lines = splitters(node)
            return Dictionary(
                lines.map { ($0.id, ResolvedNode.list(node.slots?[$0.id])) }, uniquingKeysWith: { first, _ in first })
        }

        @MainActor
        var view: some View {
            NSplitGrid(groups: cells, splitters: splitters, look: look, focused: focused) { cell, _ in
                ScenarioChildren(nodes: cell.content)
            } splitter: { line in
                ScenarioChildren(nodes: handles[line.id] ?? [])
            }
        }
    }
}
