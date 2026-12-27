import Testing

@testable import NibtreeKit

/// The cases of `quickOpenModel.test.ts`; those of the symbols are in `OutlineRowTests`.
@Suite("Quick Open")
struct QuickOpenModelTests {
    private let folders = [WorkspaceFolder(root: "/repo", name: "repo")]

    private func read(_ typed: String) -> String {
        let (mode, text) = QuickOpenMode.read(typed)
        return "\(mode) \(text)"
    }

    private func rows(_ paths: String...) -> [SearchRow] {
        SearchRow.rows(of: paths, in: folders)
    }

    @Test("the first letter says what is looked for")
    func modes() {
        #expect(read("") == "files ")
        #expect(read(" cart.ts ") == "files cart.ts")
        #expect(read(">git push") == "commands git push")
        #expect(read("> ") == "commands ")
        #expect(read(":120:5") == "line 120:5")
        #expect(read("?") == "help ")
        #expect(read(" >git") == "files >git")
        #expect(read("cart.ts:42") == "files cart.ts:42")
        #expect(read("@render") == "symbols render")
        #expect(read("#Cart") == "workspaceSymbols Cart")
        #expect(QuickOpenList.help.entries.map(\.row) == QuickOpenMode.allCases.map { .help($0) })
        #expect(QuickOpenMode.allCases.map(\.prefix) == ["", ">", ":", "@", "#", "?"])
    }

    @Test("reads a line and maybe a column, also while it is typed")
    func lines() {
        func read(_ text: String) -> [Int?]? {
            GoToLineRow.read(text).map { [$0.line, $0.column] }
        }
        #expect(read("120") == [120, nil])
        #expect(read("120:5") == [120, 5])
        #expect(read(" 120 , 5 ") == [120, 5])
        #expect(read("120:") == [120, nil])
        #expect(read("0") == [1, nil])
        for text in ["", "abc", "12:x", "99999999999999999999", "1 2", "12:3:4", "٣"] {
            #expect(read(text) == nil, "\(text)")
        }
    }

    @Test("says where Return goes, and stops at the last line")
    func lineRow() {
        let caret = CaretInfo(line: 12, column: 4, lineCount: 340)
        #expect(
            GoToLineRow("", caret).label == "Current line: 12, column 4. Type a line number between 1 and 340.")
        #expect(GoToLineRow("", caret).target == nil)
        #expect(GoToLineRow("120", caret).label == "Go to line 120")
        #expect(GoToLineRow("120", caret).target == TextPlace(line: 120))
        #expect(GoToLineRow("120:5", caret).label == "Go to line 120, column 5")
        #expect(GoToLineRow("120:5", caret).target == TextPlace(line: 120, column: 5))
        #expect(GoToLineRow("9000", caret).target == TextPlace(line: 340))
        #expect(GoToLineRow("x", caret).target == nil)
        #expect(GoToLineRow("10", nil).label == "Open a text editor to go to a line")
    }

    @Test("the file on the screen goes last")
    func order() {
        let all = ["/repo/a", "/repo/b", "/repo/c"]
        #expect(QuickOpenList.recentOrder(all, shown: "/repo/a") == ["/repo/b", "/repo/c", "/repo/a"])
        #expect(QuickOpenList.recentOrder(["/repo/a"], shown: "/repo/z") == ["/repo/a"])
        #expect(QuickOpenList.recentOrder(["/repo/a"], shown: nil) == ["/repo/a"])
    }

    @Test("recent files match by folder and name")
    func recent() {
        let files = rows("/repo/src/cart.ts", "/repo/src/lib/App.svelte", "/repo/README.md")
        #expect(SearchRow.matching(files, "").count == 3)
        let app = SearchRow.matching(files, "app")
        #expect(app.map(\.path) == ["/repo/src/lib/App.svelte"])
        #expect(app.first?.name.ranges == [0..<3])
        #expect(SearchRow.matching(files, "srcart").map(\.path) == ["/repo/src/cart.ts"])
        #expect(SearchRow.matching(files, "nothing").isEmpty)
        // Of two that match alike the more recent one is first.
        #expect(SearchRow.matching(rows("/repo/b1", "/repo/b2"), "b").map(\.name.text) == ["b1", "b2"])
    }

    @Test("recent files come first, and the others once")
    func files() {
        let recent = rows("/repo/src/cart.ts")
        let found = rows("/repo/src/cart.ts", "/repo/src/cart.test.ts")
        let list = QuickOpenList(recent: recent, found: found, hasQuery: true)
        #expect(list.entries.map(\.id) == ["r:/repo/src/cart.ts", "f:/repo/src/cart.test.ts"])
        #expect(list.entries.map(\.section) == ["Recently opened", "File results"])
        let without = QuickOpenList(recent: [], found: found, hasQuery: true)
        #expect(without.entries.map(\.section) == [nil, nil])
        #expect(QuickOpenList(recent: recent, found: found, hasQuery: false).entries.count == 1)
    }
}

/// The cases of `quickOpenItems.test.ts`.
@Suite("Quick Open's list")
struct QuickOpenItemsTests {
    @Test("a sentence, or a line out of range, is said in place of rows")
    func empty() {
        #expect(QuickOpenList(saying: "No files match").emptyText == "No files match")
        let line = QuickOpenList(GoToLineRow("x", CaretInfo(line: 1, column: 1, lineCount: 9)))
        #expect(line.entries.isEmpty)
        #expect(line.emptyText == "Type a line number between 1 and 9, then :column if needed")
    }

    @Test("a line to go to is a row")
    func line() {
        let list = QuickOpenList(GoToLineRow("4", CaretInfo(line: 1, column: 1, lineCount: 9)))
        #expect(list.entries.map(\.row) == [.line("Go to line 4", TextPlace(line: 4))])
        #expect(list.emptyText.isEmpty)
    }
}
