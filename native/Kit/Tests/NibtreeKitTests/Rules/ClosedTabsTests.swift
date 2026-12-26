import Testing

@testable import NibtreeKit

/// The cases of `closedTabs.test.ts`.
@Suite("Closed tabs")
struct ClosedTabsTests {
    private func stack(_ paths: String...) -> ClosedTabs {
        var stack = ClosedTabs()
        stack.push(paths.map { ClosedTab(path: $0, index: 0) })
        return stack
    }

    @Test("the newest is last, no path is in it twice, and the oldest go")
    func push() {
        var closed = stack("/a", "/b")
        closed.push([ClosedTab(path: "/a", index: 3)])
        #expect(closed.tabs.map(\.path) == ["/b", "/a"])
        #expect(closed.tabs[1].index == 3)
        var many = ClosedTabs()
        many.push((0..<ClosedTabs.most + 4).map { ClosedTab(path: "/f\($0)", index: 0) })
        #expect(many.tabs.count == ClosedTabs.most)
        #expect(many.tabs[0].path == "/f4")
        many.push([ClosedTab(path: "/new", index: 0)])
        #expect(many.tabs.last?.path == "/new")
        #expect(many.tabs.count == ClosedTabs.most)
    }

    @Test("gives the newest that can open again, and drops the ones that cannot")
    func pop() {
        var closed = stack("/a", "/b", "/c")
        #expect(closed.pop { $0.path != "/c" }?.path == "/b")
        #expect(closed.tabs.map(\.path) == ["/a"])
        #expect(closed.pop { _ in false } == nil)
        #expect(closed.tabs.isEmpty)
    }

    @Test("takes the last place of the caret")
    func position() {
        var closed = stack("/a", "/b")
        let position = TabPosition(line: 9, column: 1, topLine: 4)
        closed.setPosition(position, of: "/a")
        closed.setPosition(position, of: "/gone")
        #expect(closed.tabs.map(\.position) == [position, nil])
    }

    @Test("comes back at its old place or at the end, as one that stays; an open one only shows")
    func reopen() {
        var strip = TabStripState()
        strip.tabs = [EditorTab(path: "/a"), EditorTab(path: "/b", isDirty: true)]
        var back = strip
        back.reopen(ClosedTab(path: "/x", index: 1, isPreview: true, isPinned: true))
        #expect(back.tabs.map(\.path) == ["/a", "/x", "/b"])
        #expect(back.tabs[1] == EditorTab(path: "/x", isPinned: true))
        #expect(back.active == "/x")
        var end = strip
        end.reopen(ClosedTab(path: "/x", index: 9))
        #expect(end.tabs.map(\.path) == ["/a", "/b", "/x"])
        var open = strip
        open.reopen(ClosedTab(path: "/b", index: 0))
        #expect(open.tabs == strip.tabs)
        #expect(open.active == "/b")
    }
}
