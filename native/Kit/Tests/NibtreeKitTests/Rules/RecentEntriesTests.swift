import Testing

@testable import NibtreeKit

/// The cases of `src/lib/views/recentEntries.test.ts`.
@Suite("Recent entries")
struct RecentEntriesTests {
    private var state: WindowState {
        var state = WindowState()
        state.recentWorkspaceFiles = ["/Users/me/work/team.nibtree-workspace", "/Users/me/old.code-workspace"]
        state.recentWorkspaces = [["/Users/me/a", "/Users/me/b"], ["/w/1", "/w/2", "/w/3", "/w/4"]]
        state.recentFolders = ["/Users/me/git-merger", "/srv/日本 é"]
        return state
    }

    private func open(_ roots: [String], file: String? = nil) -> OpenWorkspace {
        OpenWorkspace(folders: roots.map { WorkspaceFolder(root: $0, name: "") }, file: file)
    }

    @Test("workspace files, then workspaces, then folders")
    func order() {
        let entries = RecentEntry.all(state, besides: nil)
        #expect(entries.map(\.label) == ["team", "old", "a, b", "1, 2, 3 +1", "git-merger", "日本 é"])
        let hints = ["workspace file", "workspace file", "2 folders", "4 folders", "~/git-merger", "/srv/日本 é"]
        #expect(entries.map(\.hint) == hints)
        #expect(entries.map(\.menuText)[0] == "team (workspace file)")
        #expect(entries.map(\.menuText)[2] == "a, b (2 folders)")
        #expect(entries.map(\.menuText)[4] == "~/git-merger")
        #expect(RecentEntry.all(WindowState(), besides: nil).isEmpty)
    }

    @Test("without what is open now")
    func besides() {
        func labels(_ workspace: OpenWorkspace) -> [String] {
            RecentEntry.all(state, besides: workspace).map(\.label)
        }
        #expect(!labels(open(["/x"], file: "/Users/me/old.code-workspace")).contains("old"))
        #expect(!labels(open(["/Users/me/a", "/Users/me/b"])).contains("a, b"))
        #expect(!labels(open(["/srv/日本 é"])).contains("日本 é"))
        #expect(labels(open(["/srv/日本 é", "/x"])).contains("日本 é"))
    }

    @Test("Clear Recent forgets the three lists and nothing else")
    func clear() {
        var state = self.state
        state.lastSession = ["/a"]
        #expect(state.hasRecent)
        state.clearRecent()
        #expect(!state.hasRecent)
        #expect(state.lastSession == ["/a"])
    }

    @Test("one thing leaves the list it is in, and only that one")
    func forget() {
        var state = self.state
        state.recentFolders.append("/w/1")
        let entries = RecentEntry.all(state, besides: nil)
        for label in ["old", "1, 2, 3 +1", "日本 é"] {
            if let entry = entries.first(where: { $0.label == label }) {
                state.forgetRecent(entry.content)
            }
        }
        #expect(RecentEntry.all(state, besides: nil).map(\.label) == ["team", "a, b", "git-merger", "1"])
        state.forgetRecent(WindowContent(folderPaths: ["/nowhere"]))
        #expect(state.recentFolders == ["/Users/me/git-merger", "/w/1"])
    }

    @Test("of 100 of each kind the file keeps the first 12, as in the current app")
    func many() {
        let paths = (1...100).map { JSONValue.string("/work/\($0)") }
        let pairs = (1...100).map { JSONValue.texts(["/a/\($0)", "/b/\($0)"]) }
        let file: JSONValue = .object([
            "recentFolders": .array(paths), "recentWorkspaces": .array(pairs), "recentWorkspaceFiles": .array(paths),
        ])
        #expect(RecentEntry.all(WindowState(reading: file), besides: nil).count == 36)
    }

    @Test("the header's menu has them first, and again for a new window")
    func header() {
        let recent = RecentEntry.all(state, besides: nil)
        let lines = HeaderMenus.workspace(open(["/x"]), recent: recent)
        #expect(lines[0] == .item(HeaderMenuItem("team", hint: "workspace file", .openRecent(recent[0].content))))
        guard case .submenu(let title, let items) = lines[6] else {
            Issue.record("no submenu after the recent things")
            return
        }
        #expect(title == "Open Recent in New Window")
        #expect(items.count == 6)
        #expect(items[5].action == .openRecentInNewWindow(WindowContent(folderPaths: ["/srv/日本 é"])))
        #expect(lines[7] == .separator)
        #expect(lines[8] == .item(HeaderMenuItem("New Window", .newWindow)))
    }
}
