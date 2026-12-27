import Testing

@testable import NibtreeKit

/// The cases of `popupRows.test.ts`.
@Suite("Rows of Search Everywhere")
struct PopupRowsTests {
    private func files(_ count: Int) -> SourceResults<SearchRow> {
        let folders = [WorkspaceFolder(root: "/w", name: "w")]
        return SourceResults(rows: SearchRow.rows(of: (0..<count).map { "/w/\($0).ts" }, in: folders), matched: count)
    }

    private func symbols(_ count: Int, of matched: Int? = nil) -> SourceResults<SymbolRow> {
        let items = (0..<count).map { Samples.symbol("Cart\($0)", .class, line: $0 + 1) }
        return SourceResults(rows: SymbolRow.rows(items, in: []), matched: matched ?? count)
    }

    private func ids(_ tab: SearchTab, _ sources: SearchPopupRow.Sources) -> [String] {
        SearchPopupRow.rows(tab, sources).map(\.id)
    }

    @Test("All shows a few of each kind and a row for the others")
    func sections() {
        let rows = SearchPopupRow.rows(
            .all,
            SearchPopupRow.Sources(hasQuery: true, files: files(1), symbols: [.classes: symbols(10, of: 1040)]))
        #expect(rows.prefix(2).map(\.id) == ["h:Files", "f:/w/0.ts"])
        #expect(rows[2] == .header("Classes"))
        #expect(rows.count == 3 + SearchPopupRow.mostInSection + 1)
        // What was not found has no heading.
        #expect(rows.last == .more(.classes, "1,034 more"))
        #expect(rows.map(\.isSelectable) == [false, true, false] + Array(repeating: true, count: 7))
    }

    @Test("without a query All and Files show the recent files, the others nothing")
    func recent() {
        let sources = SearchPopupRow.Sources(
            hasQuery: false, recent: files(1).rows, files: files(2), symbols: [.all: symbols(2)])
        #expect(ids(.all, sources) == ["h:Recent Files", "r:/w/0.ts"])
        #expect(ids(.files, sources) == ["h:Recent Files", "r:/w/0.ts"])
        for tab in [SearchTab.classes, .symbols, .text] {
            #expect(ids(tab, sources).isEmpty)
        }
        #expect(ids(.files, SearchPopupRow.Sources()).isEmpty)
    }

    @Test("every row has an id of its own")
    func unique() {
        let sources = SearchPopupRow.Sources(
            hasQuery: true, files: files(10), symbols: [.classes: symbols(10), .members: symbols(10)])
        let ids = ids(.all, sources)
        #expect(Set(ids).count == ids.count)
    }

    @Test("counts, and says when there are more")
    func labels() {
        #expect(files(3).label(.file) == "3 files")
        #expect(symbols(2).label(.class) == "2 classes")
        #expect(symbols(1).label(.class) == "1 class")
        #expect(symbols(0).label(.symbol) == "0 symbols")
        #expect(symbols(2, of: 5000).label(.class) == "Showing the first 2 of 5,000")
    }
}
