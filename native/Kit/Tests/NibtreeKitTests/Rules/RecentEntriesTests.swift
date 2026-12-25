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
