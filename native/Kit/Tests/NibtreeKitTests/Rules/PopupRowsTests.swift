import Testing

@testable import NibtreeKit

/// The cases of `popupRows.test.ts` and `searchTexts.test.ts` that are about files.
@Suite("Rows of Search Everywhere")
struct PopupRowsTests {
    private func files(_ count: Int) -> [SearchRow] {
        SearchRow.rows(of: (0..<count).map { "/w/\($0).ts" }, in: [WorkspaceFolder(root: "/w", name: "w")])
    }

    private func ids(_ tab: SearchTab, _ hasQuery: Bool, _ found: Int, of matched: Int, recent: Int = 0) -> [String] {
        SearchPopupRow.rows(
            tab, hasQuery: hasQuery, recent: files(recent), files: SourceResults(rows: files(found), matched: matched)
        ).map(\.id)
    }

    @Test("All shows a few of each kind and a row for the others")
    func sections() {
        let rows = SearchPopupRow.rows(
            .all, hasQuery: true, recent: files(3), files: SourceResults(rows: files(10), matched: 1040))
        #expect(rows.count == 1 + SearchPopupRow.mostInSection + 1)
        #expect(rows.first == .header("Files"))
        #expect(rows.last == .more(.files, "1,034 more"))
        #expect(rows.map(\.isSelectable) == [false] + Array(repeating: true, count: 7))
        #expect(ids(.all, true, 6, of: 6).last == "f:/w/5.ts")
        #expect(ids(.all, true, 0, of: 0).isEmpty)
        #expect(Set(rows.map(\.id)).count == rows.count)
    }

    @Test("without a query All and Files show the recent files")
    func recent() {
        #expect(ids(.all, false, 2, of: 2, recent: 1) == ["h:Recent Files", "r:/w/0.ts"])
        #expect(ids(.files, false, 0, of: 0, recent: 1) == ["h:Recent Files", "r:/w/0.ts"])
        #expect(ids(.files, false, 0, of: 0).isEmpty)
        #expect(ids(.classes, false, 0, of: 0, recent: 1).isEmpty)
        #expect(ids(.files, true, 10, of: 400).count == 10)
    }

    @Test("counts, and says when there are more")
    func labels() {
        #expect(SourceResults(rows: files(3), matched: 3).label(.file) == "3 files")
        #expect(SourceResults().label(.file) == "0 files")
        #expect(SourceResults(rows: files(2), matched: 5000).label(.file) == "Showing the first 2 of 5,000")
    }

    private func texts(
        _ tab: SearchTab = .files, hasQuery: Bool = false, index: FileSearchProgress? = nil, error: String? = nil
    ) -> SearchTexts {
        SearchTexts(
            tab: tab, hasQuery: hasQuery, files: SourceResults(rows: files(1), matched: 1), index: index, error: error)
    }

    @Test("the words around the rows")
    func words() {
        let growing = FileSearchProgress(indexed: 1200, done: false, truncated: false)
        #expect(texts(index: growing).status == "Indexing 1,200 files...")
        #expect(texts().status == "")
        #expect(texts(hasQuery: true).status == "1 file")
        #expect(texts(.all, hasQuery: true).status == "")
        #expect(texts(hasQuery: true, index: growing, error: "Disk gone").status == "Disk gone")
        let full = FileSearchProgress(indexed: 500_000, done: true, truncated: true)
        #expect(texts(index: full).capped == "Only the first 500,000 files are searched")
        #expect(texts().capped == nil)
        #expect(texts().empty == "No recent files")
        #expect(texts(hasQuery: true).empty == "No files match")
        #expect(texts(.all, hasQuery: true).empty == "Nothing found")
        #expect(texts(hasQuery: true, index: growing).empty == "Indexing...")
    }
}

/// The cases of `searchTabs.test.ts`.
@Suite("Tabs of Search Everywhere")
struct SearchTabsTests {
    @Test("Tab goes round")
    func steps() {
        let all: [SearchTab] = [.all, .classes, .files, .symbols, .text]
        #expect(SearchTab.all.stepped(1, in: all) == .classes)
        #expect(SearchTab.text.stepped(1, in: all) == .all)
        #expect(SearchTab.all.stepped(-1, in: all) == .text)
        #expect(SearchTab.all.stepped(1) == .files)
        #expect(SearchTab.all.stepped(-1) == .files)
    }

    @Test("the keys of a tab go to it")
    func commands() {
        #expect(SearchTab(for: .searchFiles) == .files)
        #expect(SearchTab(for: .editGoToFile) == .files)
        #expect(SearchTab(for: .editGoToClass) == .classes)
        #expect(SearchTab(for: .editGoToSymbol) == .symbols)
        #expect(SearchTab(for: .editReplaceInFiles) == .text)
        #expect(SearchTab(for: .viewCommandPalette) == nil)
        #expect(SearchTab(for: .viewSidebar) == nil)
    }

    @Test("a short selection of one line is looked for")
    func selection() {
        #expect(SearchTab.query(ofSelection: "calculateTotal") == "calculateTotal")
        #expect(SearchTab.query(ofSelection: "cart total") == "cart total")
        let long = String(repeating: "x", count: SearchTab.longestSelection)
        #expect(SearchTab.query(ofSelection: long) == long)
        for text in ["", "   ", "first\nsecond", "first\r\nsecond", long + "x"] {
            #expect(SearchTab.query(ofSelection: text) == "")
        }
    }
}
