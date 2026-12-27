import Testing

@testable import NibtreeKit

/// The cases of `symbolSearchModel.test.ts`.
@Suite("Rows of symbols")
struct SymbolSearchModelTests {
    private let one = [WorkspaceFolder(root: "/w", name: "w")]
    private let two = [WorkspaceFolder(root: "/w", name: "w"), WorkspaceFolder(root: "/other", name: "other")]

    @Test("the name with what matches, its class, and the file with its line")
    func row() throws {
        let item = Samples.symbol("add", .method, in: "Cart", line: 42, indices: [0, 1])
        let row = try #require(SymbolRow.rows([item], in: one).first)
        #expect(row.badge.letter == "M" && row.badge.label == "Method" && row.badge.tone == .function)
        #expect(row.name.ranges == [0..<2])
        #expect(row.container?.text == "Cart" && row.inContainer?.text == "in Cart")
        #expect(row.location == "cart.ts:42")
        #expect(row.title == "src/cart.ts:42")
        #expect(row.id == "/w/src/cart.ts:42:3:add")
        #expect(row.place == TextPlace(line: 42, column: 3))
    }

    @Test("marks the class of a query with a dot, and has none where there is none")
    func container() throws {
        let item = SymbolSearchItem(
            name: "add", kind: .method, container: "\u{1F600}Cart", path: "/w/a.ts", root: "/w", relativePath: "a.ts",
            line: 1, column: 1, indices: [], containerIndices: [1], score: 1)
        // The core counts code points, the screen UTF-16 units.
        #expect(SymbolRow.rows([item], in: one).first?.container?.ranges == [2..<3])
        #expect(SymbolRow.rows([item], in: one).first?.inContainer?.ranges == [5..<6])
        #expect(SymbolRow.rows([Samples.symbol("f", .function, line: 1)], in: one).first?.container == nil)
    }

    @Test("the folder leads the title only when there are several")
    func title() {
        let item = Samples.symbol("add", .method, line: 42, root: "/other")
        #expect(SymbolRow.rows([item], in: two).first?.title == "other/src/cart.ts:42")
    }

    @Test("every kind has a letter")
    func kinds() {
        let letters = SymbolKind.known.map { SymbolBadgeLook($0).letter }.joined()
        #expect(letters == "CITSETPRONFMKH")
        #expect(SymbolBadgeLook(.unknown("macro")).letter == "F")
        #expect(SymbolKind(word: "class") == .class && SymbolKind.protocol.word == "protocol")
    }
}

/// `outlineRows` in `quickOpenModel.test.ts`.
@Suite("Symbols of the editor's text")
struct OutlineRowTests {
    private let items = [
        OutlineItem(name: "Cart", kind: .class, container: nil, line: 1, column: 1, depth: 0),
        OutlineItem(name: "addItem", kind: .method, container: "Cart", line: 2, column: 3, depth: 1),
        OutlineItem(name: "total", kind: .function, container: nil, line: 9, column: 1, depth: 0),
        OutlineItem(name: "Install", kind: .heading, container: nil, line: 12, column: 1, depth: 9),
    ]

    @Test("without a query they are as in the file")
    func order() {
        let rows = OutlineRow.rows(items, " ")
        #expect(rows.map(\.place.line) == [1, 2, 9, 12])
        #expect(rows.map(\.depth) == [0, 1, 0, 6])
        #expect(rows.map(\.badge.label) == ["Class", "Method", "Function", "Heading"])
    }

    @Test("with one the best is first")
    func query() {
        let rows = OutlineRow.rows(items, "add")
        #expect(rows.map(\.place.line) == [2] && rows.first?.name.ranges == [0..<3] && rows.first?.depth == 0)
        #expect(OutlineRow.rows(items, "t").first?.place.line == 9)
        #expect(OutlineRow.rows(items, "zzz").isEmpty)
    }

    @Test("there is a limit")
    func most() {
        let many = (1...50).map {
            OutlineItem(name: "f\($0)", kind: .function, container: nil, line: $0, column: 1, depth: 0)
        }
        #expect(OutlineRow.rows(many, "", most: 10).count == 10)
        #expect(OutlineRow.rows(many, "f", most: 10).count == 10)
    }

    @Test("Quick Open says why there are none")
    func words() {
        func empty(_ result: OutlineResult?, _ query: String = "", hasFile: Bool = true) -> String {
            QuickOpenList(outline: result, query, hasFile: hasFile).emptyText
        }
        #expect(empty(nil, hasFile: false) == "Open a file in the editor to go to its symbols")
        #expect(empty(nil) == "Reading symbols...")
        #expect(empty(OutlineResult(supported: false)) == "No symbols for this kind of file")
        #expect(empty(OutlineResult()) == "No symbols in this file")
        #expect(empty(OutlineResult(truncated: true)) == "The file is too big to list its symbols")
        #expect(empty(OutlineResult(items: items), "zzz") == "No symbols match")
        #expect(QuickOpenList(outline: OutlineResult(items: items), "", hasFile: true).entries.count == 4)
    }
}
