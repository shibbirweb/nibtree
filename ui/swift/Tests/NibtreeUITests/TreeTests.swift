import AppKit
import NibtreeTokens
import SwiftUI
import Testing

@testable import NibtreeUI

/// A small project for the tree's rules and drags.
private struct Entry: NTreeNode {
    let id: String
    let label: String
    var children: [Entry]?

    static let project = [
        Entry(
            id: "src", label: "src",
            children: [
                Entry(id: "src/lib", label: "lib", children: [Entry(id: "src/lib/a.ts", label: "a.ts")]),
                Entry(id: "src/main.ts", label: "main.ts"),
            ]),
        Entry(id: "empty", label: "empty", children: []),
        Entry(id: "README.md", label: "README.md"),
    ]
}

/// The tree's keys and drop rules (logic/treeModel.ts and treeDrag.ts), and its size.
@Suite("Tree")
@MainActor
struct TreeTests {
    private let rows = NTreeModel.rows(Entry.project, expanded: ["src", "src/lib"])
    private let parents = NTreeDrop.parents(Entry.project)

    private func action(_ key: NListInput.Key, at index: Int?) -> NTreeAction? {
        NTreeModel.action(for: key, at: index, in: rows)
    }

    private func place(_ rowId: String?, _ ids: [String], _ mode: NTreeDropMode = .move) -> NTreeDropPlace? {
        NTreeDrop.place(
            for: NTreeDropHit(rowId: rowId, inside: true), dragging: ids, mode: mode, parents: parents,
            isFolder: { ["src", "src/lib", "empty"].contains($0) })
    }

    @Test("Up, Down, Home and End move within the rows")
    func moves() {
        #expect(action(.step(.down), at: 0) == .select(1))
        #expect(action(.step(.down), at: 5) == .select(5))
        #expect(action(.step(.down), at: nil) == .select(0))
        #expect(action(.step(.up), at: 0) == .select(0))
        #expect(action(.step(.up), at: nil) == .select(0))
        #expect(action(.step(.home), at: 4) == .select(0))
        #expect(action(.step(.end), at: 3) == .select(5))
    }

    @Test("Right opens a folder or goes in, Left closes it or goes to its parent")
    func folds() {
        #expect(action(.right, at: 0) == .select(1))
        #expect(action(.right, at: 4) == .expand("empty"))
        #expect(action(.right, at: 5) == nil)
        #expect(action(.left, at: 1) == .collapse("src/lib"))
        #expect(action(.left, at: 2) == .select(1))
        #expect(action(.left, at: 5) == nil)
        #expect(action(.left, at: nil) == nil)
    }

    @Test("Return opens a file and folds a folder; other keys are not the tree's")
    func returnKey() {
        #expect(action(.enter, at: 2) == .open("src/lib/a.ts"))
        #expect(action(.enter, at: 0) == .collapse("src"))
        #expect(action(.enter, at: 4) == .expand("empty"))
        #expect(action(.letter("x"), at: 0) == nil)
        #expect(action(.step(.pageDown), at: 0) == nil)
        #expect(NTreeModel.action(for: .step(.down), at: nil, in: [NTreeRowData<Entry>]()) == nil)
    }

    @Test("a node is found in a closed folder too")
    func find() {
        #expect(NTreeModel.find("src/lib/a.ts", in: Entry.project)?.label == "a.ts")
        #expect(NTreeModel.find("missing", in: Entry.project) == nil)
    }

    @Test("every node knows its parent; the top ones have none")
    func parentIds() {
        #expect(parents == ["src/lib": "src", "src/lib/a.ts": "src/lib", "src/main.ts": "src"])
    }

    @Test("a drop goes into a folder, a file's folder or the top level")
    func drops() {
        #expect(place("src/lib", ["README.md"]) == .folder("src/lib"))
        #expect(place("src/main.ts", ["README.md"]) == .folder("src"))
        #expect(place(nil, ["src/main.ts"]) == .top)
        #expect(place("README.md", ["src/main.ts"]) == .top)
    }

    @Test("no drop outside the tree, into a dragged folder or below it, or a move to where the rows are")
    func refuses() {
        let outside = NTreeDropHit(rowId: "src", inside: false)
        #expect(
            NTreeDrop.place(
                for: outside, dragging: ["README.md"], mode: .move, parents: parents, isFolder: { _ in true }) == nil)
        #expect(place("src/lib", ["src"]) == nil)
        #expect(place("src/lib", ["src/lib"], .copy) == nil)
        #expect(place("src/main.ts", ["src/main.ts"]) == nil)
        #expect(place("README.md", ["empty", "README.md"]) == nil)
        #expect(place("empty", []) == nil)
        #expect(place("src/main.ts", ["src/main.ts"], .copy) == .folder("src"))
    }

    @Test("a dragged row is named, several are counted")
    func text() {
        #expect(NTreeDrop.text(["cart.ts"], mode: .move) == "Move cart.ts")
        #expect(NTreeDrop.text(["a", "b", "c"], mode: .copy) == "Copy 3 items")
    }

    @Test("it is as tall as its list and the padding, or as the room on offer")
    func height() {
        let size = { (height: NViewHeight, empty: String, open: Bool) -> CGFloat in
            let tree = NTree(nodes: open ? [] : Entry.project, label: "Files", height: height, empty: empty)
            let view = NSHostingController(rootView: tree.fixedSize(horizontal: false, vertical: true))
            return view.sizeThatFits(in: CGSize(width: 300, height: 1000)).height
        }
        let padding: CGFloat = 2 * GMTreeTokens.paddingY
        #expect(size(.fill, "", false) == 3 * GMTreeTokens.rowHeight + padding)
        #expect(size(.medium, "", false) == GMViewHeight.medium + padding)
        #expect(size(.fill, "", true) == padding)
        #expect(size(.small, "Nothing here", true) > GMViewHeight.small + padding)
        let filled = NSHostingController(rootView: NTree(nodes: Entry.project, label: "Files"))
        #expect(filled.sizeThatFits(in: CGSize(width: 300, height: 200)).height == 200)
    }
}

/// The drag of a tree's rows (logic/treeDragger.svelte.ts), without a window: nothing scrolls.
@Suite("Tree drag")
@MainActor
struct TreeDragTests {
    /// What a drag did to the tree.
    private final class Log {
        var shown: NTreeDrag?
        var dropped: (ids: [String], place: NTreeDropPlace, mode: NTreeDropMode)?
    }

    private let rows = NTreeModel.rows(Entry.project, expanded: ["src"])

    /// A dragger over the rows src, src/lib, src/main.ts, empty and README.md in a tree 300 by 200 points.
    private func dragger(_ log: Log) -> NTreeDragger {
        let rows = rows
        let dragger = NTreeDragger()
        dragger.placed.size = CGSize(width: 300, height: 200)
        dragger.placed.list = CGRect(x: 0, y: 4, width: 300, height: 192)
        dragger.host = NTreeDragHost(
            rowCount: rows.count, rowId: { rows.indices.contains($0) ? rows[$0].node.id : nil },
            canDrag: { rows[$0].node.id != "empty" }, idsFor: { [$0] },
            isFolder: { id in rows.contains { $0.node.id == id && $0.isFolder } },
            isClosedFolder: { id in rows.contains { $0.node.id == id && $0.isFolder && !$0.expanded } },
            parents: { NTreeDrop.parents(Entry.project) }, open: { _ in },
            drop: { log.dropped = ($0, $1, $2) }, show: { log.shown = $0 })
        return dragger
    }

    /// The middle of a row.
    private func spot(_ row: Int) -> CGPoint { CGPoint(x: 80, y: 4 + (CGFloat(row) + 0.5) * GMTreeTokens.rowHeight) }

    @Test("a spot finds its row, and none in the padding or under the rows")
    func rowAt() {
        let dragger = dragger(Log())
        #expect(dragger.row(at: spot(0)) == 0)
        #expect(dragger.row(at: spot(4)) == 4)
        #expect(dragger.row(at: spot(5)) == nil)
        #expect(dragger.row(at: CGPoint(x: 80, y: 2)) == nil)
    }

    @Test("a row dropped on a folder moves there; Option copies")
    func drop() {
        let log = Log()
        let dragger = dragger(log)
        dragger.moved(from: spot(4), to: spot(1), modifiers: [])
        #expect(log.shown?.target == .folder("src/lib"))
        #expect(log.shown?.mode == .move)
        dragger.released()
        #expect(log.shown == nil)
        #expect(log.dropped?.ids == ["README.md"])
        #expect(log.dropped?.place == .folder("src/lib"))
        dragger.moved(from: spot(2), to: spot(2), modifiers: .option)
        dragger.released()
        #expect(log.dropped?.mode == .copy)
        #expect(log.dropped?.place == .folder("src"))
    }

    @Test("Escape cancels until the button comes up, and a press with Shift or on a fixed row does not drag")
    func cancels() {
        let log = Log()
        let dragger = dragger(log)
        #expect(!dragger.escape())
        dragger.moved(from: spot(4), to: spot(1), modifiers: [])
        #expect(dragger.escape())
        dragger.moved(from: spot(4), to: spot(0), modifiers: [])
        #expect(dragger.drag == nil)
        dragger.released()
        dragger.moved(from: spot(4), to: spot(0), modifiers: .shift)
        #expect(dragger.drag == nil)
        dragger.released()
        dragger.moved(from: spot(3), to: spot(0), modifiers: [])
        #expect(dragger.drag == nil)
        dragger.released()
        #expect(log.dropped == nil)
    }

    @Test("a drag from outside copies, and tells where it lands")
    func outside() {
        let dragger = dragger(Log())
        dragger.outside(at: spot(2), ids: ["/tmp/new.ts"])
        #expect(dragger.drag?.mode == .copy)
        #expect(dragger.endOutside() == .folder("src"))
        #expect(dragger.drag == nil)
        dragger.outside(at: CGPoint(x: 400, y: 20), ids: ["/tmp/new.ts"])
        #expect(dragger.endOutside() == nil)
        #expect(dragger.endOutside() == nil)
    }
}
