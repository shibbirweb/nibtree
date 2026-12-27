import Testing

@testable import NibtreeKit

/// The cases of `searchTexts.test.ts`.
@Suite("Words of Search Everywhere")
struct SearchTextsTests {
    private let growing = FileSearchProgress(indexed: 1200, done: false, truncated: false)
    private let growingSymbols = SymbolSearchProgress(files: 1200, symbols: 7, done: false, truncated: false)

    @Test("says that an index is made, then counts what shows")
    func status() {
        #expect(SearchTexts(tab: .files, fileIndex: growing).status == "Indexing 1,200 files...")
        #expect(SearchTexts(tab: .all, symbolIndex: growingSymbols).status == "Indexing symbols in 1,200 files...")
        #expect(SearchTexts(tab: .classes, fileIndex: growing).status == "")
        #expect(SearchTexts(tab: .files, symbolIndex: growingSymbols).status == "")
        #expect(SearchTexts(tab: .files).status == "")
        #expect(SearchTexts(tab: .files, hasQuery: true).status == "0 files")
        #expect(SearchTexts(tab: .classes, hasQuery: true).status == "0 classes")
        #expect(SearchTexts(tab: .symbols, hasQuery: true).status == "0 symbols")
        #expect(SearchTexts(tab: .all, hasQuery: true).status == "")
        #expect(SearchTexts(tab: .files, fileIndex: growing, error: "Disk gone").status == "Disk gone")
        #expect(SearchTexts(tab: .text, replacing: .counting).status == "Counting matches...")
        #expect(SearchTexts(tab: .text, replacing: .writing).status == "Replacing...")
        #expect(SearchTexts(tab: .text, isTextRunning: true).status == "Searching...")
    }

    @Test("only what is wrong with this tab is said in the color of a warning")
    func errors() {
        #expect(SearchTexts(tab: .text, text: TextResults(error: "Bad")).isError)
        #expect(!SearchTexts(tab: .text, error: "Disk gone").isError)
        #expect(SearchTexts(tab: .files, error: "Disk gone").isError)
        #expect(!SearchTexts(tab: .files, text: TextResults(error: "Bad")).isError)
    }

    @Test("says when an index is full")
    func capped() {
        let files = FileSearchProgress(indexed: 500_000, done: true, truncated: true)
        let symbols = SymbolSearchProgress(files: 9, symbols: 2_000_000, done: true, truncated: true)
        #expect(SearchTexts(tab: .text, fileIndex: files).capped == "Only the first 500,000 files are searched")
        #expect(SearchTexts(tab: .symbols, symbolIndex: symbols).capped == "Only the first 2,000,000 symbols are kept")
        #expect(SearchTexts(tab: .symbols, fileIndex: files).capped == nil)
        #expect(SearchTexts(tab: .files, symbolIndex: symbols).capped == nil)
        #expect(SearchTexts(tab: .files).capped == nil)
    }

    @Test("explains an empty list")
    func empty() {
        #expect(SearchTexts(tab: .files).empty == "No recent files")
        #expect(SearchTexts(tab: .classes).empty == "Type a class, interface or type name")
        #expect(
            SearchTexts(tab: .symbols).empty == "Type a function, method or constant name (Cart.add works too)")
        #expect(SearchTexts(tab: .text, query: "a").empty == "Type at least 2 characters to search file contents")
        #expect(SearchTexts(tab: .text, query: "ab").empty == "No matches")
        #expect(SearchTexts(tab: .text, query: "ab", isTextRunning: true).empty == "Searching...")
        #expect(SearchTexts(tab: .files, hasQuery: true).empty == "No files match")
        #expect(SearchTexts(tab: .classes, hasQuery: true).empty == "No classes match")
        #expect(SearchTexts(tab: .symbols, hasQuery: true).empty == "No symbols match")
        #expect(SearchTexts(tab: .all, hasQuery: true).empty == "Nothing found")
        #expect(SearchTexts(tab: .files, hasQuery: true, fileIndex: growing).empty == "Indexing...")
        #expect(SearchTexts(tab: .classes, hasQuery: true, symbolIndex: growingSymbols).empty == "Indexing...")
        #expect(SearchTexts(tab: .classes, hasQuery: true, hasAnswer: false).empty == "")
    }

    @Test("a placeholder for each tab")
    func placeholders() {
        #expect(SearchTexts.placeholder(.all) == "Search files, classes and symbols")
        #expect(SearchTexts.placeholder(.text) == "Search file contents")
    }
}

/// `countLabel.test.ts`.
@Suite("Counts in words")
struct CountLabelTests {
    @Test("one, and more")
    func labels() {
        #expect(CountWords.label(1, .class) == "1 class")
        #expect(CountWords.label(2, .class) == "2 classes")
        #expect(CountWords.label(0, .class) == "0 classes")
        #expect(CountWords.label(1, .match) == "1 match")
        #expect(CountWords.label(3, .match) == "3 matches")
        #expect(CountWords.label(1, .file) == "1 file")
        #expect(CountWords.label(5000, .file) == "5,000 files")
        #expect(CountWords.label(1, .symbol) == "1 symbol")
        #expect(CountWords.label(7, .symbol) == "7 symbols")
    }
}
