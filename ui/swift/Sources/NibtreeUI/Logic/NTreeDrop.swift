import Foundation

/// What a drop in a tree does with the rows: moves them, or copies them while Option is down.
public enum NTreeDropMode: String, CaseIterable, Sendable {
    case move, copy
}

/// Where a drop in a tree goes: its top level, or the folder with this id.
public enum NTreeDropPlace: Equatable, Sendable {
    case top
    case folder(String)
}

/// What the pointer of a drag is over.
struct NTreeDropHit: Equatable, Sendable {
    /// The row under the pointer, or nil over the tree's empty part.
    var rowId: String?
    /// Whether the pointer is over the tree at all.
    var inside: Bool
}

/// Where dragged rows may land in a tree: the Swift side of ui/web `logic/treeDrag.ts` (its scrolling is
/// `NDragScroll`).
enum NTreeDrop {
    /// Hovering a closed folder this long during a drag opens it.
    static let hoverOpen: Duration = .milliseconds(600)

    /// Each node's parent id, for every node, open or not; a node at the top has none.
    static func parents<Node: NTreeNode>(_ nodes: [Node]) -> [String: String] {
        var parents: [String: String] = [:]
        func visit(_ node: Node) {
            for child in node.children ?? [] {
                parents[child.id] = node.id
                visit(child)
            }
        }
        nodes.forEach(visit)
        return parents
    }

    /// The place a drop goes to: the folder under the pointer, a file's folder, or the top level. Nil when there is
    /// nowhere to drop: outside the tree, into a dragged folder or one inside it, or a move to where the rows are.
    static func place(
        for hit: NTreeDropHit, dragging ids: [String], mode: NTreeDropMode, parents: [String: String],
        isFolder: (String) -> Bool
    ) -> NTreeDropPlace? {
        guard hit.inside, !ids.isEmpty else {
            return nil
        }
        let folder = hit.rowId.flatMap { rowId in isFolder(rowId) ? rowId : parents[rowId] }
        if let folder, ids.contains(where: { isInside(folder, folder: $0, parents: parents) }) {
            return nil
        }
        if mode == .move, ids.allSatisfy({ parents[$0] == folder }) {
            return nil
        }
        guard let folder else {
            return .top
        }
        return .folder(folder)
    }

    /// Whether a node is the folder itself or anywhere inside it.
    static func isInside(_ id: String, folder: String, parents: [String: String]) -> Bool {
        var current: String? = id
        while let now = current {
            if now == folder {
                return true
            }
            current = parents[now]
        }
        return false
    }

    /// The text that follows the pointer: "Move cart.ts", "Copy 3 items".
    static func text(_ labels: [String], mode: NTreeDropMode) -> String {
        let what = labels.count == 1 ? labels[0] : "\(labels.count) items"
        return "\(mode == .copy ? "Copy" : "Move") \(what)"
    }
}
