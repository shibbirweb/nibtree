import CoreGraphics
import NibtreeTokens
import SwiftUI
import Testing

@testable import NibtreeUI

/// TreeRow.svelte's flex row and the tree rules it draws (logic/treeModel.ts).
@Suite("TreeRow")
@MainActor
struct TreeRowTests {
    private struct Entry: NTreeNode {
        let id: String
        let label: String
        var children: [Entry]?
    }

    private static let nodes = [
        Entry(
            id: "src", label: "src",
            children: [
                Entry(id: "src/lib", label: "lib", children: [Entry(id: "src/lib/a.ts", label: "a.ts")]),
                Entry(id: "src/main.ts", label: "main.ts"),
            ]),
        Entry(id: "empty", label: "empty", children: []),
        Entry(id: "README.md", label: "README.md"),
    ]

    private func look(
        _ label: String = "main.ts", depth: Int = 0, icon: GMIconName? = .file, renaming: Bool = false,
        decoration: NTreeDecoration? = nil
    ) -> NTreeRowLook {
        NTreeRowLook(
            row: NTreeRowData(node: Entry(id: label, label: label), depth: depth), icon: icon, selected: false,
            focused: false, decoration: decoration, renaming: renaming, dropTarget: false)
    }

    private let end: CGFloat = 300 - GMTreeTokens.paddingRight

    @Test("open folders' children follow them, with their depth and parent")
    func rows() {
        let rows = NTreeModel.rows(Self.nodes, expanded: ["src"])
        #expect(rows.map(\.node.id) == ["src", "src/lib", "src/main.ts", "empty", "README.md"])
        #expect(rows.map(\.depth) == [0, 1, 1, 0, 0])
        #expect(rows.map(\.isFolder) == [true, true, false, true, false])
        #expect(rows.map(\.expanded) == [true, false, false, false, false])
        #expect(rows[1].parent == "src")
        #expect(rows[0].parent == nil)
    }

    @Test("an open folder in a closed one shows nothing")
    func closedAbove() {
        #expect(NTreeModel.rows(Self.nodes, expanded: ["src/lib"]).map(\.node.id) == ["src", "empty", "README.md"])
    }

    @Test("a rename selects a file's name up to its last dot, and all of a folder's")
    func renameSelection() {
        #expect(NTreeModel.renameSelection("notes.final.txt", isFolder: false) == 11)
        #expect(NTreeModel.renameSelection("my.folder", isFolder: true) == 9)
        #expect(NTreeModel.renameSelection(".gitignore", isFolder: false) == 10)
        #expect(NTreeModel.renameSelection("Makefile", isFolder: false) == 8)
        #expect(NTreeModel.renameSelection("", isFolder: false) == 0)
    }

    @Test("every level indents by a step, and a leaf keeps the chevron's column")
    func indent() {
        let parts = look(depth: 2).parts(width: 300, icon: nil, detail: nil)
        let left: CGFloat = GMTreeTokens.indent + 2 * GMTreeTokens.indentStep
        #expect(parts.chevron == left)
        let icon: CGFloat = left + GMTreeTokens.chevron + GMTreeTokens.gap
        #expect(parts.icon == icon)
        #expect(parts.name == icon + NIconSize.normal.points + GMTreeTokens.gap)
        #expect(look(depth: 2, icon: nil).parts(width: 300, icon: nil, detail: nil).name == icon)
    }

    @Test("a badge, a dot and the ignored mark sit at the row's end")
    func marks() {
        let badge = look(decoration: NTreeDecoration(badge: "M")).parts(width: 300, icon: nil, detail: nil)
        #expect(abs((badge.mark ?? 0) + GMTreeTokens.badgeWidth - end) < 0.001)
        let dot = look(decoration: NTreeDecoration(dot: true)).parts(width: 300, icon: nil, detail: nil)
        #expect(abs((dot.mark ?? 0) + GMTreeTokens.dotSize + GMTreeTokens.dotInset - end) < 0.001)
        let ignored = look(decoration: NTreeDecoration(ignored: true)).parts(width: 300, icon: nil, detail: nil)
        #expect(abs((ignored.mark ?? 0) - (badge.mark ?? 0)) < 0.001)
    }

    @Test("after a detail a badge follows it, while the ignored mark shares the free room with it")
    func detail() {
        let badge = look(decoration: NTreeDecoration(badge: "M")).parts(width: 300, icon: nil, detail: 40)
        let after: CGFloat = (badge.detail ?? 0) + 40 + GMTreeTokens.gap + GMSpace.s3
        #expect(abs((badge.mark ?? 0) - after) < 0.001)
        #expect(abs((badge.mark ?? 0) + GMTreeTokens.badgeWidth - end) < 0.001)
        let ignored = look(decoration: NTreeDecoration(ignored: true)).parts(width: 300, icon: nil, detail: 40)
        let before = (ignored.detail ?? 0) - ignored.name - ignored.nameWidth
        let between = (ignored.mark ?? 0) - (ignored.detail ?? 0) - 40
        #expect(abs(before - between) < 0.001)
        #expect(before > GMTreeTokens.gap)
    }

    @Test("a long name gives way; the tag and the badge keep their room")
    func longName() {
        let decoration = NTreeDecoration(badge: "M", tag: "LFS")
        let row = look(String(repeating: "long", count: 40), decoration: decoration)
        let parts = row.parts(width: 200, icon: nil, detail: nil)
        #expect(abs(parts.name + parts.nameWidth + GMTreeTokens.gap - (parts.tag ?? 0)) < 0.001)
        let markEnd: CGFloat = (parts.mark ?? 0) + GMTreeTokens.badgeWidth
        #expect(abs(markEnd - (200 - GMTreeTokens.paddingRight)) < 0.001)
        #expect(row.parts(width: 20, icon: nil, detail: nil).nameWidth == 0)
    }

    @Test("the rename field takes all the free room")
    func renaming() {
        let parts = look(renaming: true).parts(width: 300, icon: nil, detail: nil)
        #expect(abs(parts.name + parts.nameWidth - end) < 0.001)
    }

    @Test("with nothing on offer the row is its parts' width")
    func natural() {
        let row = look(decoration: NTreeDecoration(badge: "M", tag: "LFS"))
        let width = row.naturalWidth(icon: nil, detail: 40, field: nil)
        let natural = row.parts(width: width, icon: nil, detail: 40)
        let wide = row.parts(width: width + 100, icon: nil, detail: 40)
        #expect(abs(natural.nameWidth - wide.nameWidth) < 0.001)
        #expect(abs((natural.mark ?? 0) + GMTreeTokens.badgeWidth + GMTreeTokens.paddingRight - width) < 0.001)
    }

    @Test("the mark's tooltip shows over the mark, the row's elsewhere")
    func help() {
        let row = look(decoration: NTreeDecoration(badge: "M", badgeTitle: "Modified", title: "src/main.ts"))
        let parts = row.parts(width: 300, icon: nil, detail: nil)
        #expect(row.help(at: 285, parts: parts) == "Modified")
        #expect(row.help(at: 50, parts: parts) == "src/main.ts")
        let ignored = look(decoration: NTreeDecoration(ignored: true))
        #expect(ignored.help(at: 285, parts: parts) == NTreeRowLook.ignoredTitle)
        #expect(ignored.help(at: 50, parts: parts) == nil)
    }

    @Test("a workspace folder's name is a bold heading, an ignored one's faint and in italics")
    func nameLook() {
        let root = look("nibtree", decoration: NTreeDecoration(root: true, repo: true)).name
        #expect(root.text == "NIBTREE")
        #expect(root.font.weight == GMFontWeight.bold)
        #expect(root.font.size == GMFontSize.xsmall)
        let ignored = look(decoration: NTreeDecoration(ignored: true)).name
        #expect(ignored.font.italic)
        #expect(ignored.tone == .textFaint)
        #expect(look(decoration: NTreeDecoration(tone: .danger, ignored: true)).name.tone == .danger)
    }
}
