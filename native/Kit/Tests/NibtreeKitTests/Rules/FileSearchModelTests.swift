import Testing

@testable import NibtreeKit

/// The cases of `fileSearchModel.test.ts` and `countLabel.test.ts`.
@Suite("Rows of files")
struct FileSearchModelTests {
    private let one = [WorkspaceFolder(root: "/w", name: "w")]
    private let two = [WorkspaceFolder(root: "/w", name: "w"), WorkspaceFolder(root: "/other", name: "other")]

    private func item(_ root: String, _ relativePath: String, _ indices: [Int] = []) -> FileSearchItem {
        FileSearchItem(
            path: "\(root)/\(relativePath)", root: root, relativePath: relativePath, indices: indices, score: 1)
    }

    @Test("marks the name and the folder")
    func marks() throws {
        let row = try #require(SearchRow.rows([item("/w", "src/cart.ts", [0, 1, 2, 4, 5, 6, 7])], in: one).first)
        #expect(row.path == "/w/src/cart.ts")
        #expect(row.name.text == "cart.ts")
        #expect(row.name.ranges == [0..<4])
        #expect(row.folder.text == "src")
        #expect(row.folder.ranges == [0..<3])
        // Its folder has an accent apart, an emoji and a flag, each more code points or units than one.
        let names = "de\u{301}/\u{1F600}\u{1F1E7}\u{1F1E9}/cafe\u{301}.txt"
        let other = try #require(SearchRow.rows([item("/w", names, [4, 8, 9])], in: one).first)
        #expect(other.name.ranges == [0..<2])
        #expect(other.folder.ranges == [4..<6])
        #expect(SearchRow.rows([item("/w", "d\u{E9}/caf\u{E9}.txt", [3, 4, 5, 6])], in: one)[0].name.ranges == [0..<4])
    }

    @Test("a folder's name leads only when there are several")
    func folders() {
        let row = SearchRow.rows([item("/other", "a/b.ts", [0, 2])], in: two)[0]
        #expect(row.folder.text == "other/a")
        #expect(row.folder.ranges == [6..<7])
        #expect(row.name.ranges == [0..<1])
        #expect(SearchRow.rows([item("/other", "b.ts")], in: two)[0].folder.text == "other")
        #expect(SearchRow.rows([item("/w", "b.ts")], in: one)[0].folder.text == "")
    }

    @Test("the file on the screen first, then the recent ones, then the tabs, each once")
    func recent() {
        let paths = SearchRow.recentPaths(
            shown: "/w/a.ts", recent: ["/w/b.ts", "/w/a.ts", "/w/c.ts"], tabs: ["/w/d.ts", "/w/b.ts"])
        #expect(paths == ["/w/a.ts", "/w/b.ts", "/w/c.ts", "/w/d.ts"])
        #expect(SearchRow.recentPaths(shown: "terminal:1", recent: ["/w/a.ts"], tabs: []) == ["/w/a.ts"])
        #expect(
            SearchRow.recentPaths(shown: nil, recent: ["/w/a", "/w/b", "/w/c"], tabs: [], most: 2)
                == ["/w/a", "/w/b"])
        // Two spellings of one name are two files.
        #expect(SearchRow.recentPaths(shown: "/w/\u{E9}", recent: ["/w/e\u{301}"], tabs: []).count == 2)
    }

    @Test("rows only for files in a workspace folder")
    func inside() {
        let rows = SearchRow.rows(of: ["/w/src/a.ts", "/elsewhere/b.ts", "/w"], in: one)
        #expect(rows.map(\.path) == ["/w/src/a.ts"])
        #expect(rows[0].folder == MarkedText("src"))
    }

    @Test("reads a line and a column as the core does")
    func places() {
        func read(_ query: String) -> [String] {
            let typed = TypedPlace(query)
            return [typed.text, typed.line.map { "\($0)" } ?? "-", typed.column.map { "\($0)" } ?? "-"]
        }
        #expect(read("cart.ts:42") == ["cart.ts", "42", "-"])
        #expect(read("cart.ts:42:7") == ["cart.ts", "42", "7"])
        #expect(read(" cart:42: ") == ["cart", "42", "-"])
        #expect(read("cart:") == ["cart", "-", "-"])
        #expect(read(":12") == ["", "12", "-"])
        #expect(read("a:b") == ["a:b", "-", "-"])
        #expect(read("a:1:2:3") == ["a:1", "2", "3"])
        #expect(read("a:99999999999999999999") == ["a", "1000000000", "-"])
        #expect(read("") == ["", "-", "-"])
        #expect(TypedPlace("cart:0").place == TextPlace(line: 1))
        #expect(TypedPlace("cart").place == nil)
    }

    @Test("counts in English")
    func counts() {
        #expect([0, 1, 5, 1234, 1_234_567].map { CountWords.label($0, .file) }
            == ["0 files", "1 file", "5 files", "1,234 files", "1,234,567 files"])
        #expect(CountWords.number(-100_000) == "-100,000")
    }
}
