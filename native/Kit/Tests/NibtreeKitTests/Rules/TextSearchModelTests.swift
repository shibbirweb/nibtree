import Foundation
import Testing

@testable import NibtreeKit

/// The cases of `textSearchModel.test.ts`.
@Suite("Lines of Find in Files")
struct TextSearchModelTests {
    private let one = [WorkspaceFolder(root: "/w", name: "w")]
    private let two = [WorkspaceFolder(root: "/w", name: "w"), WorkspaceFolder(root: "/v", name: "v")]

    private func ranges(_ text: String, _ ranges: [[Int]]) -> [Range<Int>] {
        MarkedText(text, unitRanges: ranges).ranges
    }

    @Test("ranges are UTF-16 units, never overlap and stay in the text")
    func marks() {
        #expect(ranges("cart = cart", [[0, 4], [7, 11]]) == [0..<4, 7..<11])
        #expect(ranges("\u{1F600} cart", [[3, 7]]) == [3..<7])
        #expect(ranges("abc", []) == [])
        #expect(ranges("abc", [[0, 2], [1, 3], [5, 9]]) == [0..<2, 2..<3])
        #expect(ranges("abc", [[1], [2, 1]]) == [])
    }

    @Test("a heading for each file and a row for each line, new ones at the end")
    func rows() {
        var results = TextResults()
        results.add(Samples.batch([Samples.found("src/cart.ts", 1, 4)]), in: one)
        guard case .textFile(let file) = results.rows[0], case .textLine(let line) = results.rows[2] else {
            Issue.record("Not a file and its lines")
            return
        }
        #expect(file.name == "cart.ts" && file.folder == "src" && file.count == 2)
        #expect(line.path == "/w/src/cart.ts" && line.place == TextPlace(line: 4, column: 5))
        #expect(line.text.ranges == [4..<8])
        #expect(results.rows.map(\.isSelectable) == [false, true, true])
        let before = results.rows
        results.add(Samples.batch([Samples.found("a.ts", 1), Samples.found("src/cart.ts", 9)], done: true), in: one)
        #expect(results.rows.count == 5 && Array(results.rows.prefix(3)) == before)
        #expect(Set(results.rows.map(\.id)).count == 5)
    }

    @Test("two spellings of an accent are two files, and several folders have their names before the path")
    func paths() {
        var results = TextResults()
        results.add(Samples.batch([Samples.found("\u{E9}.ts", 1), Samples.found("e\u{301}.ts", 1)]), in: two)
        #expect(results.rows.count == 4)
        #expect(Set(results.rows.map(\.id)).count == 4)
        results.add(Samples.batch([Samples.found("src/lib/b.ts", 1)]), in: two)
        let folders = results.rows.compactMap { row in
            if case .textFile(let file) = row { file.folder } else { nil }
        }
        #expect(folders == ["w", "w", "w/src/lib"])
    }

    @Test("the status counts lines and files")
    func status() {
        func status(_ matches: Int, _ files: Int, more: Bool = false, isRunning: Bool = false) -> String {
            var results = TextResults()
            results.add(
                TextSearchBatch(
                    files: [], done: true, matches: matches, filesMatched: files, filesSearched: 9, more: more,
                    error: nil), in: one)
            return results.status(isRunning: isRunning)
        }
        #expect(status(12, 3) == "12 matches in 3 files")
        #expect(status(1, 1) == "1 match in 1 file")
        #expect(status(2000, 3, more: true) == "Showing the first 2,000 matches in 3 files")
        #expect(status(12, 3, isRunning: true) == "Searching... 12 matches in 3 files")
        #expect(status(0, 0, isRunning: true) == "Searching...")
        #expect(status(0, 0) == "")
        #expect(TextResults(error: "Invalid regular expression: x").status(isRunning: false).hasSuffix("x"))
    }

    @Test("needs two letters, counted in code points")
    func searchable() {
        #expect(!TextResults.isSearchable("a"))
        #expect(!TextResults.isSearchable("\u{1F600}"))
        #expect(!TextResults.isSearchable("\u{E9}"))
        #expect(TextResults.isSearchable("e\u{301}"))
        #expect(TextResults.isSearchable("ab"))
    }

    @Test("the numbers grow, also over a start and when the clock goes back")
    func numbers() {
        let now = Date(timeIntervalSince1970: 1)
        let first = SearchNumbers.next(after: 0, at: now)
        #expect(first == 1_000_000)
        #expect(SearchNumbers.next(after: first, at: now) == first + 1)
        #expect(SearchNumbers.next(after: first, at: Date(timeIntervalSince1970: 0.5)) == first + 1)
        #expect(SearchNumbers.next(after: first, at: Date(timeIntervalSince1970: 2)) == 2_000_000)
    }
}
