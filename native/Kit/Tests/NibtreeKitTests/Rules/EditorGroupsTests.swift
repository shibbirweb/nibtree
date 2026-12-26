import Testing

@testable import NibtreeKit

/// The cases of `editorGroups.test.ts`.
@Suite("Editor groups")
struct EditorGroupsTests {
    private func open(_ paths: String...) -> EditorGroups {
        var groups = EditorGroups()
        for path in paths {
            groups.open(path, in: 0, pin: true)
        }
        return groups
    }

    /// Left with /a and /b, right with /c, the right one focused.
    private var split: EditorGroups {
        with(open("/a", "/b")) { $0.open("/c", in: $0.nextId, pin: true) }
    }

    private func with(_ groups: EditorGroups, _ change: (inout EditorGroups) -> Void) -> EditorGroups {
        var next = groups
        change(&next)
        return next
    }

    private func paths(_ groups: EditorGroups) -> [[String]] { groups.groups.map { $0.tabs.map(\.path) } }

    @Test("starts with one empty group, and an unknown one is the focused one")
    func one() {
        let empty = EditorGroups()
        #expect(empty.groups.count == 1)
        #expect(empty.focused.id == 0)
        #expect(empty.allTabs.isEmpty)
        let groups = with(empty) { $0.open("/a", in: 7, pin: true) }
        #expect(groups.focused.active == "/a")
        #expect(groups.target(of: "/a") == 0)
        #expect(with(groups) { $0.focus(7) }.focusedId == 0)
    }

    @Test("makes a group on demand, by a split of the focused one")
    func makes() {
        #expect(paths(split) == [["/a", "/b"], ["/c"]])
        #expect(split.focusedId == 1 && split.nextId == 2 && split.focused.active == "/c")
        let three = with(split) { $0.open("/d", in: 2, pin: true, .down) }
        #expect(paths(three) == [["/a", "/b"], ["/c"], ["/d"]])
        #expect(three.layout.rects()[2] == GroupRect(x: 0.5, y: 0.5, width: 0.5, height: 0.5))
    }

    @Test("never makes more than the most groups")
    func most() {
        let full = with(split) { groups in
            for index in 0..<GroupLayout.mostGroups {
                groups.split("/c", index % 2 == 0 ? .down : .right)
            }
        }
        #expect(full.groups.count == GroupLayout.mostGroups)
        #expect(!full.canSplit("/c"))
        #expect(full.target(of: "/c", toSide: true) != full.focusedId)
        #expect(with(full) { $0.open("/d", in: $0.nextId, pin: true) }.groups.count == GroupLayout.mostGroups)
    }

    @Test("shows a tab where it is open, the focused group first, or to the side")
    func targets() {
        #expect(split.target(of: "/a") == 0)
        #expect(split.target(of: "/new") == 1)
        let both = with(split) { $0.open("/a", in: 1, pin: true) }
        #expect(both.target(of: "/a") == 1)
        #expect(with(both) { $0.focus(0) }.target(of: "/a") == 0)
        #expect(open("/a").target(of: "/a", toSide: true) == 1)
        #expect(split.target(of: "/a", toSide: true) == 0)
        #expect(both.allTabs.map(\.path) == ["/a", "/b", "/c"])
        #expect(both.holders(of: "/a") == [0, 1])
    }

    @Test("keeps a tab that is no file in one group", arguments: ["commit:abcd1234@/repo", "untitled:k3j2x9"])
    func others(tabPath: String) {
        let moved = with(open("/a", tabPath)) { $0.split(tabPath, .right) }
        #expect(paths(moved) == [["/a"], [tabPath]])
    }

    @Test("counts a tab as closed only when no group has it")
    func closed() {
        let both = with(split) { $0.open("/a", in: 1, pin: true) }
        let left = with(both) { $0.change(0) { $0.close(["/a"]) } }
        #expect(both.closed(in: left).isEmpty)
        let everywhere = with(both) { $0.change(nil) { $0.close(["/a"]) } }
        #expect(both.closed(in: everywhere).map(\.path) == ["/a"])
        #expect(with(both) { $0.change(nil) { $0.close(["/gone"]) } } == both)
    }

    @Test("an empty group goes, and the focus to its neighbor; the first one stays while it shows the Diff or the Log")
    func dropsEmpty() {
        let right = with(split) { groups in
            groups.change(1) { $0.close(["/c"]) }
            groups.dropEmpty(keepsFirst: false)
        }
        #expect(right.groups.map(\.id) == [0] && right.focusedId == 0)
        let emptied = with(split) { groups in
            groups.focus(0)
            groups.change(0) { $0.close(["/a", "/b"]) }
        }
        let left = with(emptied) { $0.dropEmpty(keepsFirst: false) }
        #expect(left.groups.map(\.id) == [1] && left.focusedId == 1)
        #expect(left.layout == .group(1))
        #expect(with(emptied) { $0.dropEmpty(keepsFirst: true) }.groups.count == 2)
        #expect(with(EditorGroups()) { $0.dropEmpty(keepsFirst: false) }.groups.count == 1)
    }

    @Test("a split shows the tab in both, and leaves the first group as it is")
    func splits() {
        let groups = open("/a", "/b")
        let next = with(groups) { $0.split("/b", .right) }
        #expect(paths(next) == [["/a", "/b"], ["/b"]])
        #expect(next.focusedId == 1)
        #expect(next.layout.rects()[1] == GroupRect(x: 0.5, width: 0.5))
        #expect(with(groups) { $0.split(nil, .right) } == groups)
        let dirty = with(groups) { groups in
            groups.change(nil) { $0.setDirty("/b", true) }
            groups.split("/b", .right)
        }
        #expect(dirty.groups.map { $0.tabs.last?.isDirty } == [true, true])
        let hidden = with(groups) { $0.split("/a", .down) }
        #expect(paths(hidden) == [["/a", "/b"], ["/a"]])
        #expect(hidden.groups[0].active == "/b")
        #expect(hidden.layout.rects()[1] == GroupRect(y: 0.5, height: 0.5))
    }

    @Test("a split of a split makes a grid, and a group that closes gives its room to its neighbor")
    func grid() {
        let grid = with(split) { groups in
            groups.focus(0)
            groups.split("/a", .down)
        }
        #expect(paths(grid) == [["/a", "/b"], ["/a"], ["/c"]])
        #expect(grid.layout.groupIds == [0, 2, 1])
        #expect(grid.layout.rects()[2] == GroupRect(y: 0.5, width: 0.5, height: 0.5))
        #expect(grid.focusedId == 2 && grid.focusedIndex == 1)
        #expect(grid.other(than: 1) == 0)
        let closed = with(grid) { $0.close(group: 2) }
        #expect(paths(closed) == [["/a", "/b"], ["/c"]])
        #expect(closed.focusedId == 1)
        #expect(closed.layout.rects()[0] == GroupRect(width: 0.5))
        let alone = with(open("/a")) { $0.close(group: 0) }
        #expect(paths(alone) == [["/a"]])
        #expect(with(split) { $0.setRatio(0.3, at: "") }.layout.rects()[1]?.x == 0.3)
    }

    @Test("moves a tab to the other group with its marks, and back")
    func moves() {
        let dirty = with(open("/a", "/b")) { $0.change(nil) { $0.setDirty("/b", true) } }
        let moved = with(dirty) { $0.move("/b", from: 0) }
        #expect(paths(moved) == [["/a"], ["/b"]])
        #expect(moved.groups[1].tabs[0].isDirty)
        #expect(moved.focusedId == 1)
        let back = with(moved) { groups in
            groups.move("/b", from: 1)
            groups.dropEmpty(keepsFirst: false)
        }
        #expect(paths(back) == [["/a", "/b"]])
        #expect(with(back) { $0.move("/gone", from: 0) } == back)
    }

    @Test("becomes one group when splitting is turned off")
    func merges() {
        let merged = with(split) { groups in
            groups.open("/a", in: 1, pin: true)
            groups.merge()
        }
        #expect(paths(merged) == [["/a", "/b", "/c"]])
        #expect(merged.groups[0].active == "/a")
        #expect(merged.focusedId == 0)
    }

    @Test("one tab limit for all groups, which never closes the tab a group shows")
    func limit() {
        let used = [PathKey("/a"): 1, PathKey("/b"): 2, PathKey("/c"): 3]
        #expect(paths(with(split) { $0.apply(limit: 2, lastUsed: used, kept: nil) }) == [["/b"], ["/c"]])
        #expect(paths(with(split) { $0.apply(limit: 1, lastUsed: used, kept: nil) }) == [["/b"], ["/c"]])
        #expect(with(split) { $0.apply(limit: 0, lastUsed: used, kept: nil) } == split)
        // A file in both counts twice, and closes only where nobody sees it.
        let both = with(split) { groups in
            groups.open("/a", in: 1, pin: true)
            groups.apply(limit: 3, lastUsed: used, kept: "/a")
        }
        #expect(paths(both) == [["/b"], ["/c", "/a"]])
    }

    @Test("finds the group a tab is in")
    func places() {
        #expect(split.place(of: "/a") == 0)
        #expect(split.place(of: "/c") == 1)
        #expect(split.place(of: "/x") == nil)
    }

    @Test("restores groups with their layout, without the empty ones")
    func restores() {
        let group = { (path: String) in TabSession.Group(tabs: [TabSession.Tab(path: path)], active: path) }
        let restored = { (groups: [TabSession.Group], layout: GroupLayout?, focused: Int) in
            EditorGroups(restoring: TabSession(groups, layout: layout, focused: focused), dirty: [PathKey("/b")])
        }
        let row = restored([group("/a"), group("/b")], nil, 1)
        #expect(paths(row) == [["/a"], ["/b"]])
        #expect(row.focusedId == 1 && row.nextId == 2)
        #expect(row.groups.map { $0.tabs[0].isDirty } == [false, true])
        #expect(paths(restored([group("/a"), TabSession.Group()], nil, 1)) == [["/a"]])
        #expect(paths(restored([TabSession.Group(), group("/b")], nil, 0)) == [["/b"]])
        #expect(restored([], nil, 0).groups.count == 1)
        let down = restored([group("/a"), group("/b")], .split(.down, ratio: 0.25, .group(0), .group(1)), 0)
        #expect(down.layout.rects()[1] == GroupRect(y: 0.25, height: 0.75))
    }
}
