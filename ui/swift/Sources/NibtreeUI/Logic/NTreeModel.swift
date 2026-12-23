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

    /// How much of a name a rename selects, in UTF-16 units: all of a folder's, a file's up to its extension.
    static func renameSelection(_ name: String, isFolder: Bool) -> Int {
        let text = name as NSString
        let dot = text.range(of: ".", options: .backwards).location
        return isFolder || dot == NSNotFound || dot == 0 ? text.length : dot
    }
}
