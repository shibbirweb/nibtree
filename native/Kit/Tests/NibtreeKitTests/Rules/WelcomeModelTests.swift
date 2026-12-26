import Testing

@testable import NibtreeKit

/// The cases of `src/lib/views/welcomeModel.test.ts`, and what the search field's keys do.
@Suite("Welcome model")
struct WelcomeModelTests {
    private var state: WindowState {
        var state = WindowState()
        state.recentWorkspaceFiles = ["/Users/me/shop.nibtree-workspace"]
        state.recentWorkspaces = [["/Users/me/code/acme", "/Users/me/code/storefront"]]
        state.recentFolders = ["/Users/me/code/design-system"]
        return state
    }

    /// The workspace file, the workspace and the folder.
    private var entries: [RecentEntry] { RecentEntry.all(state, besides: nil) }

    @Test("the first letters of the first two words, or two letters of a single one")
    func initials() {
        let cases = [
            "design-system": "DS", "payments_api v2": "PA", "nibTree": "NT", "acme, storefront": "AS",
            "acme": "AC", "x": "X", ".dotfiles": "DO", "---": "?", "": "?", "日本 é": "日É", "日本語": "日本",
            "v2Beta": "VB", "- 7 -": "7",
        ]
        for (name, letters) in cases {
            #expect(WelcomeList.projectInitials(name) == letters, "\(name)")
        }
    }

    @Test("an entry has the id, and so the color, of the workspace it opens")
    func colors() {
        let folder = { (root: String) in WorkspaceFolder(root: root, name: "") }
        let open = [
            OpenWorkspace(folders: [folder("/Users/me/code/acme")], file: "/Users/me/shop.nibtree-workspace"),
            OpenWorkspace(
                folders: ["/Users/me/code/acme", "/Users/me/code/storefront"].map(folder), file: nil),
            OpenWorkspace(folders: [folder("/Users/me/code/design-system")], file: nil),
        ]
        #expect(entries.map(\.id) == open.map(\.id))
        #expect(entries[1].id == "/Users/me/code/acme\n/Users/me/code/storefront")
    }

    @Test("names each entry by its paths, with the home folder as ~")
    func paths() {
        #expect(WelcomeList.entryPaths(entries[0]) == ["/Users/me/shop.nibtree-workspace"])
        #expect(WelcomeList.entrySubtitle(entries[0]) == "~/shop.nibtree-workspace")
        #expect(WelcomeList.entrySubtitle(entries[1]) == "~/code/acme, ~/code/storefront")
        #expect(WelcomeList.entryPaths(entries[2]) == ["/Users/me/code/design-system"])
    }

    @Test("filters by every word of the search, in names and paths")
    func filter() {
        func found(_ query: String) -> [String] {
            WelcomeList.filterEntries(entries, by: query).map(\.label)
        }
        #expect(found("") == ["shop", "acme, storefront", "design-system"])
        #expect(found("  ").count == 3)
        #expect(found("DESIGN") == ["design-system"])
        #expect(found("code store") == ["acme, storefront"])
        #expect(found("shop") == ["shop"])
        #expect(found("nothing").isEmpty)
    }

    @Test("two folders with one name differ by their paths")
    func sameNames() {
        var state = WindowState()
        state.recentFolders = ["/work/api", "/old/api"]
        let entries = RecentEntry.all(state, besides: nil)
        #expect(entries.map(\.label) == ["api", "api"])
        #expect(WelcomeList.filterEntries(entries, by: "api old").map(\.id) == ["/old/api"])
    }

    @Test("moves with the arrows and stops at the ends")
    func moves() {
        let move = { (index: Int, key: WelcomeKey, count: Int) in
            WelcomeList.moveSelection(from: index, by: key, count: count)
        }
        #expect(move(0, .down, 3) == 1)
        #expect(move(2, .down, 3) == 2)
        #expect(move(0, .up, 3) == 0)
        #expect(move(1, .end, 3) == 2)
        #expect(move(2, .home, 3) == 0)
        #expect(move(0, .enter, 3) == nil)
        #expect(move(0, .down, 0) == nil)
    }

    @Test("the search field's keys: Home, End and the removing ones only while it is empty")
    func keys() {
        func effect(
            _ key: WelcomeKey, command: Bool = false, control: Bool = false, count: Int = 3, query: String = ""
        ) -> WelcomeEffect? {
            WelcomeList.effect(of: key, command: command, control: control, at: 1, of: count, query: query)
        }
        #expect(effect(.down, query: "a") == .pick(2))
        #expect(effect(.up) == .pick(0))
        #expect(effect(.end) == .pick(2))
        #expect(effect(.home, query: "a") == nil)
        #expect(effect(.enter) == .open(inNewWindow: false))
        #expect(effect(.enter, command: true, query: "a") == .open(inNewWindow: true))
        #expect(effect(.enter, control: true) == .open(inNewWindow: true))
        #expect(effect(.enter, count: 0) == nil)
        #expect(effect(.delete) == .remove)
        #expect(effect(.delete, query: "a") == nil)
        #expect(effect(.backspace) == nil)
        #expect(effect(.backspace, command: true) == .remove)
        #expect(effect(.backspace, command: true, query: " ") == nil)
        #expect(effect(.backspace, command: true, count: 0) == nil)
    }

    @Test("the words of each page, for the scenes")
    func words() {
        let words = { (page: WelcomePage, query: String) in
            WelcomeList.shownWords(state, page: page, query: query)
        }
        #expect(words(.projects, "shop") == ["shop"])
        #expect(words(.projects, "zzz") == ["No recent project matches \"zzz\"."])
        #expect(words(.customize, "").contains("Rounded panels"))
        #expect(words(.learn, "").contains("Documentation"))
        #expect(WelcomeList.shownWords(WindowState(), page: .projects, query: "") == ["Welcome to Nibtree"])
    }

    @Test("dropped: one folder, several, a workspace file, and what is none of them")
    func dropped() {
        #expect(DroppedItems(folderPaths: ["/a é"], filePaths: []).content == WindowContent(folderPaths: ["/a é"]))
        let several = DroppedItems(folderPaths: ["/a", "/b"], filePaths: ["/n.txt"])
        #expect(several.content == WindowContent(folderPaths: ["/a", "/b"]))
        #expect(several.refusal == "n.txt is not a folder")
        let file = DroppedItems(folderPaths: [], filePaths: ["/x/w.code-workspace"])
        #expect(file.content == WindowContent(folderPaths: [], workspaceFile: "/x/w.code-workspace"))
        #expect(file.refusal == nil)
        let mixed = DroppedItems(folderPaths: ["/a"], filePaths: ["/x/w.code-workspace"])
        #expect(mixed.content == WindowContent(folderPaths: ["/a"]))
        #expect(mixed.refusal == "w.code-workspace was not opened")
        let others = DroppedItems(folderPaths: [], filePaths: ["/n.txt", "/m.txt"])
        #expect(others.content == nil)
        #expect(others.refusal == "2 of the dropped items were not opened")
    }
}
