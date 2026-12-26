import Testing

@testable import NibtreeKit

/// The cases of `src/lib/stores/tabs.test.ts`. A tab is written as its path with "*" for a preview, "!" for unsaved
/// edits and "^" for a pinned one.
@Suite("Tabs")
struct TabsTests {
    private func strip(_ words: String..., active: String? = nil) -> TabStripState {
        var strip = TabStripState()
        strip.tabs = words.map { word in
            EditorTab(
                path: word.filter { !"*!^".contains($0) }, isPreview: word.contains("*"), isDirty: word.contains("!"),
                isPinned: word.contains("^"))
        }
        strip.active = active ?? strip.tabs.first?.path
        return strip
    }

    private func words(_ strip: TabStripState) -> [String] {
        strip.tabs.map { tab in
            tab.path + (tab.isPreview ? "*" : "") + (tab.isDirty ? "!" : "") + (tab.isPinned ? "^" : "")
        }
    }

    private func after(_ strip: TabStripState, _ change: (inout TabStripState) -> Void) -> TabStripState {
        var next = strip
        change(&next)
        return next
    }

    @Test("a single click replaces the preview tab, a double click keeps it")
    func opens() {
        var strip = TabStripState()
        strip.open("/a.ts", pin: false)
        strip.open("/b.ts", pin: false)
        #expect(words(strip) == ["/b.ts*"])
        #expect(strip.active == "/b.ts")
        strip.open("/b.ts", pin: true)
        #expect(words(strip) == ["/b.ts"])
    }

    @Test("a new tab goes after the active one, never among the pinned, and edits keep a preview")
    func places() {
        #expect(words(after(strip("/a", "/b")) { $0.open("/c", pin: false) }) == ["/a", "/c*", "/b"])
        let pinned = after(strip("/a^", "/b^", "/c")) { $0.open("/d", pin: true) }
        #expect(words(pinned) == ["/a^", "/b^", "/d", "/c"])
        #expect(pinned.active == "/d")
        #expect(words(after(strip("/a*!")) { $0.open("/b", pin: false) }) == ["/a*!", "/b*"])
    }

    @Test("edits and Keep Open make a preview one that stays")
    func keeps() {
        let edited = after(strip("/a*")) { $0.setDirty("/a", true) }
        #expect(words(edited) == ["/a!"])
        #expect(words(after(edited) { $0.setDirty("/a", false) }) == ["/a"])
        #expect(words(after(strip("/a*")) { $0.keep("/a") }) == ["/a"])
        #expect(after(edited) { $0.setDirty("/gone", true) } == edited)
    }

    @Test("closing shows the right neighbor, then the left one, and leaves another active tab alone")
    func closes() {
        let three = strip("/a", "/b", "/c", active: "/b")
        #expect(after(three) { $0.close(["/b"]) }.active == "/c")
        #expect(after(strip("/a", "/b", "/c", active: "/c")) { $0.close(["/c"]) }.active == "/b")
        #expect(after(three) { $0.close(["/a", "/b", "/c"]) }.active == nil)
        #expect(after(three) { $0.close(["/b", "/c"]) }.active == "/a")
        let others = after(three) { $0.close(three.others(than: "/b")) }
        #expect(words(others) == ["/b"])
        #expect(others.active == "/b")
        #expect(three.right(of: "/a") == ["/b", "/c"])
        #expect(three.right(of: "/gone") == [])
    }

    @Test("Close Others, to the Right and All leave pinned tabs")
    func bulkCloses() {
        let mixed = strip("/a^", "/b", "/c^", "/d")
        #expect(mixed.others(than: "/b") == ["/d"])
        #expect(mixed.right(of: "/a") == ["/b", "/d"])
        #expect(mixed.unpinned == ["/b", "/d"])
    }

    @Test("next and previous go round, and start at an end when no tab shows")
    func neighbors() {
        let three = strip("/a", "/b", "/c")
        #expect(three.neighbor(of: "/a", step: 1) == "/b")
        #expect(three.neighbor(of: "/c", step: 1) == "/a")
        #expect(three.neighbor(of: "/a", step: -1) == "/c")
        #expect(three.neighbor(of: nil, step: 1) == "/a")
        #expect(three.neighbor(of: nil, step: -1) == "/c")
        #expect(three.neighbor(of: "/gone", step: 1) == "/a")
        #expect(TabStripState().neighbor(of: nil, step: 1) == nil)
    }

    @Test("pinning goes to the end of the pinned tabs, unpinning to the start of the others")
    func pins() {
        let four = strip("/a^", "/b^", "/c", "/d*")
        #expect(words(after(four) { $0.setPinned("/d", true) }) == ["/a^", "/b^", "/d^", "/c"])
        #expect(words(after(four) { $0.setPinned("/a", false) }) == ["/b^", "/a", "/c", "/d*"])
        #expect(after(four) { $0.setPinned("/a", true) } == four)
        #expect(after(four) { $0.setPinned("/gone", true) } == four)
        #expect(words(after(strip("/a", "/b^", "/c", "/d^")) { $0.putPinnedFirst() }) == ["/b^", "/d^", "/a", "/c"])
    }

    @Test("a drag moves to a gap, counted before the move")
    func moves() {
        let four = strip("/a", "/b", "/c", "/d")
        let moved = { (path: String, gap: Int) in words(after(four) { $0.move(path, toGap: gap) }) }
        #expect(moved("/a", 3) == ["/b", "/c", "/a", "/d"])
        #expect(moved("/a", 4) == ["/b", "/c", "/d", "/a"])
        #expect(moved("/d", 0) == ["/d", "/a", "/b", "/c"])
        #expect(moved("/c", 1) == ["/a", "/c", "/b", "/d"])
        #expect(moved("/b", 1) == words(four))
        #expect(moved("/b", 2) == words(four))
        #expect(moved("/gone", 0) == words(four))
    }

    @Test("a drag never pins or unpins, and keeps the tab's flags")
    func movesOnItsSide() {
        let four = strip("/a^", "/b^", "/c!", "/d*")
        let moved = { (path: String, gap: Int) in words(after(four) { $0.move(path, toGap: gap) }) }
        #expect(moved("/d", 0) == ["/a^", "/b^", "/d*", "/c!"])
        #expect(moved("/c", 0) == words(four))
        #expect(moved("/a", 4) == ["/b^", "/a^", "/c!", "/d*"])
        #expect(moved("/b", 3) == words(four))
        #expect(moved("/c", 99) == ["/a^", "/b^", "/d*", "/c!"])
    }

    @Test("the lone tab is a title only in single tab mode with the setting on; the Diff tab counts")
    func title() {
        let shows = { (isOn: Bool, limit: Int, count: Int, extra: Int) in
            TabStripState.showsTitle(isOn: isOn, tabLimit: limit, tabCount: count, extraTabs: extra)
        }
        #expect(shows(true, 1, 1, 0))
        #expect(!shows(false, 1, 1, 0))
        #expect(!shows(true, 0, 1, 0))
        #expect(!shows(true, 5, 1, 0))
        #expect(shows(true, 1, 0, 1))
        #expect(!shows(true, 1, 1, 1))
        #expect(!shows(true, 1, 0, 0))
        #expect(!shows(true, 1, 2, 0))
    }

    @Test("tabs follow renamed files and moved folders, and fold into one that is open there")
    func follows() {
        let open = strip("/w/src/cart.ts", "/w/lib/a.ts*", "/w/README.md!", active: "/w/lib/a.ts")
        let moves = PathIndex([
            WorkspacePaths.Move(from: "/w/src/cart.ts", to: "/w/src/basket.ts"),
            WorkspacePaths.Move(from: "/w/lib", to: "/w/src/lib"),
        ])
        let moved = after(open) { $0.follow(moves) }
        #expect(words(moved) == ["/w/src/basket.ts", "/w/src/lib/a.ts*", "/w/README.md!"])
        #expect(moved.active == "/w/src/lib/a.ts")
        let both = after(strip("/w/src/cart.ts", "/w/lib/a.ts", "/w/src/basket.ts")) { $0.follow(moves) }
        #expect(words(both) == ["/w/src/basket.ts", "/w/src/lib/a.ts"])
        #expect(both.active == "/w/src/basket.ts")
        let elsewhere = PathIndex([WorkspacePaths.Move(from: "/w/docs", to: "/w/guide")])
        #expect(after(open) { $0.follow(elsewhere) } == open)
        let commit = strip("commit:abc123@/w")
        #expect(after(commit) { $0.follow(PathIndex([WorkspacePaths.Move(from: "/w", to: "/x")])) } == commit)
    }

    @Test("a text without a file becomes the tab of the file it was saved as")
    func replaces() {
        let open = strip("/w/a.ts", "untitled:abc1!^", "/w/b.ts", active: "untitled:abc1")
        let saved = after(open) { $0.replace("untitled:abc1", with: "/w/new.md") }
        #expect(words(saved) == ["/w/a.ts", "/w/new.md^", "/w/b.ts"])
        #expect(saved.active == "/w/new.md")
        let known = after(open) { $0.replace("untitled:abc1", with: "/w/a.ts") }
        #expect(words(known) == ["/w/a.ts", "/w/b.ts"])
        #expect(known.active == "/w/a.ts")
        #expect(after(known) { $0.replace("untitled:abc1", with: "/w/c.ts") } == known)
    }

    @Test("two spellings of an accent are two files")
    func accents() {
        let (one, two) = ("/w/\u{E9}.ts", "/w/e\u{301}.ts")
        var strip = TabStripState()
        strip.open(one, pin: true)
        strip.open(two, pin: true)
        #expect(strip.tabs.count == 2)
        #expect(strip.activeIndex == 1)
        strip.close([two])
        #expect(strip.tabs.map { PathKey($0.path) } == [PathKey(one)])
        #expect(TabLabel.labels(of: [one, two]).map(\.hint) == [nil, nil])
    }
}

/// The parts of `editorGroups.test.ts` that one group needs.
@Suite("Editor groups")
struct EditorGroupsTests {
    private func open(_ paths: String...) -> EditorGroups {
        var groups = EditorGroups()
        for path in paths {
            groups.open(path, in: 0, pin: true)
        }
        return groups
    }

    @Test("starts with one empty group, and an unknown one is the focused one")
    func one() {
        let empty = EditorGroups()
        #expect(empty.groups.count == 1)
        #expect(empty.focused.id == 0)
        #expect(empty.allTabs.isEmpty)
        var groups = empty
        groups.open("/a", in: 7, pin: true)
        #expect(groups.focused.active == "/a")
        #expect(groups.target(of: "/a") == 0)
        groups.focus(7)
        #expect(groups.focusedId == 0)
    }

    @Test("says which tabs closed, and nothing changes when none does")
    func closed() {
        let groups = open("/a", "/b")
        var next = groups
        next.change(nil) { $0.close(["/gone"]) }
        #expect(next == groups)
        next.change(0) { $0.close(["/a"]) }
        #expect(groups.closed(in: next).map(\.path) == ["/a"])
        #expect(groups.place(of: "/a") == 0)
        #expect(next.place(of: "/a") == nil)
        next.change(3) { $0.close(["/b"]) }
        #expect(next.allTabs.map(\.path) == ["/b"])
    }

    @Test("the tab limit never closes the tab that shows")
    func limit() {
        var groups = open("/a", "/b", "/c")
        groups.open("/a", in: 0, pin: true)
        groups.apply(limit: 1, lastUsed: [:], kept: nil)
        #expect(groups.allTabs.map(\.path) == ["/a"])
    }
}
