import Foundation

/// A node of a tree: a file, or a folder when it has `children` (an empty array for a folder with nothing in it).
public protocol NTreeNode {
    var id: String { get }
    var label: String { get }
    var children: [Self]? { get }
}

/// How a row looks beyond its name: a tone (git status colors), struck through (deleted), a badge letter and more: the
/// Swift side of ui/web's `TreeDecoration` (logic/treeModel.ts).
public struct NTreeDecoration: Equatable, Sendable {
    public var tone: NText.Tone?
    public var strike: Bool
    public var badge: String?
    /// A pending cut: the name and icon half faded.
    public var cut: Bool
    /// Ignored by git: the name and icon faint, the name in italics, and a circle with a slash at the end.
    public var ignored: Bool
    /// A workspace folder in a multi-folder workspace: its name as a section header.
    public var root: Bool
    /// A repository folder: its icon in the accent color.
    public var repo: Bool
    /// A small outlined mark after the name, such as LFS.
    public var tag: String?
    /// The badge's tooltip, such as "Modified, not staged".
    public var badgeTitle: String?
    /// A small dot in the tone at the end, such as a folder holding changes.
    public var dot: Bool
    /// The row's tooltip, such as the full path.
    public var title: String?
    /// Shown elsewhere now, such as the file open in the editor: a quiet highlight.
    public var open: Bool

    public init(
        tone: NText.Tone? = nil, strike: Bool = false, badge: String? = nil, cut: Bool = false, ignored: Bool = false,
        root: Bool = false, repo: Bool = false, tag: String? = nil, badgeTitle: String? = nil, dot: Bool = false,
        title: String? = nil, open: Bool = false
    ) {
        self.tone = tone
        self.strike = strike
        self.badge = badge
        self.cut = cut
        self.ignored = ignored
        self.root = root
        self.repo = repo
        self.tag = tag
        self.badgeTitle = badgeTitle
        self.dot = dot
        self.title = title
        self.open = open
    }
}

/// A node as a row on screen: how deep it sits, its parent's id and whether it is an open folder.
public struct NTreeRowData<Node: NTreeNode> {
    public let node: Node
    public let depth: Int
    public let parent: String?
    public let isFolder: Bool
    public let expanded: Bool

    public init(node: Node, depth: Int = 0, parent: String? = nil, isFolder: Bool = false, expanded: Bool = false) {
        self.node = node
        self.depth = depth
        self.parent = parent
        self.isFolder = isFolder
        self.expanded = expanded
    }
}

extension NTreeRowData: Sendable where Node: Sendable {}

/// What a key asks a tree to do: `select` a row by its index, the rest by the row's id.
enum NTreeAction: Equatable, Sendable {
    case select(Int)
    case expand(String), collapse(String), open(String)
}

/// The rules of ui/web's logic/treeModel.ts and TreeRow.svelte.
public enum NTreeModel {
    /// The tree as the rows on screen: an open folder's children follow it.
    public static func rows<Node: NTreeNode>(_ nodes: [Node], expanded: Set<String>) -> [NTreeRowData<Node>] {
        var rows: [NTreeRowData<Node>] = []
        func visit(_ list: [Node], depth: Int, parent: String?) {
            for node in list {
                let open = node.children != nil && expanded.contains(node.id)
                rows.append(
                    NTreeRowData(
                        node: node, depth: depth, parent: parent, isFolder: node.children != nil, expanded: open))
                if open {
                    visit(node.children ?? [], depth: depth + 1, parent: node.id)
                }
            }
        }
        visit(nodes, depth: 0, parent: nil)
        return rows
    }

    /// What a key does on the row at `index` (nil when none is selected); nil for a key the tree does not use.
    static func action<Node: NTreeNode>(
        for key: NListInput.Key, at index: Int?, in rows: [NTreeRowData<Node>]
    ) -> NTreeAction? {
        guard !rows.isEmpty else {
            return nil
        }
        let row = index.flatMap { rows.indices.contains($0) ? rows[$0] : nil }
        let current = index ?? -1
        switch key {
        case .step(.down):
            return .select(min(rows.count - 1, current + 1))
        case .step(.up):
            return .select(max(0, current - 1))
        case .step(.home):
            return .select(0)
        case .step(.end):
            return .select(rows.count - 1)
        case .right:
            guard let row, row.isFolder else {
                return nil
            }
            return row.expanded ? .select(current + 1) : .expand(row.node.id)
        case .left:
            if let row, row.expanded {
                return .collapse(row.node.id)
            }
            guard let parent = row?.parent, let above = rows.firstIndex(where: { $0.node.id == parent }) else {
                return nil
            }
            return .select(above)
        case .enter:
            guard let row else {
                return nil
            }
            guard row.isFolder else {
                return .open(row.node.id)
            }
            return row.expanded ? .collapse(row.node.id) : .expand(row.node.id)
        case .step(.pageUp), .step(.pageDown), .menu, .f10, .letter:
            return nil
        }
    }

    /// The node with this id, in an open folder or not.
    static func find<Node: NTreeNode>(_ id: String, in nodes: [Node]) -> Node? {
        for node in nodes {
            if node.id == id {
                return node
            }
            if let children = node.children, let found = find(id, in: children) {
                return found
            }
        }
        return nil
    }

    /// How much of a name a rename selects, in UTF-16 units: all of a folder's, a file's up to its extension.
    static func renameSelection(_ name: String, isFolder: Bool) -> Int {
        let text = name as NSString
        let dot = text.range(of: ".", options: .backwards).location
        return isFolder || dot == NSNotFound || dot == 0 ? text.length : dot
    }
}
