import NibtreeCode
import Testing

/// The cases of `src/lib/editor/findModel.test.ts`, and what Replace, Next and Exclude do.
@Suite("Find model")
struct FindModelTests {
    private let limit = NCodeFindLimit(.seconds(60))
    private let words = NCodeWords(.plain)

    private func find(_ query: NCodeFindQuery) throws -> NCodeFind {
        try #require(try NCodeFind(query, words: words))
    }

    private func count(
        _ text: String, _ query: NCodeFindQuery, selection: Range<Int> = 0..<0, most: Int = NCodeFindCount.most
    ) throws -> NCodeFindCount {
        let all = try find(query).all(in: NCodeFindText(text), most: most, limit: limit)
        return NCodeFindCount(all.matches.map(\.range), isCut: all.isCut, selection: selection)
    }

    @Test("a plain text is read as it is, without case and in words when asked")
    func plain() throws {
        // Without Regex a typed \n is two characters.
        #expect(
            try count("a\\nb a\nb", NCodeFindQuery("a\\nb", matchesCase: true, wholeWords: true)).total == 1)
        let text = "Cart cart carts"
        #expect(try count(text, NCodeFindQuery("cart")).total == 3)
        #expect(try count(text, NCodeFindQuery("cart", matchesCase: true)).total == 2)
        #expect(try count(text, NCodeFindQuery("cart", wholeWords: true)).total == 2)
        #expect(try count("ada@home bob@work", NCodeFindQuery("(\\w+)@(\\w+)", isPattern: true)).total == 2)
        #expect(try NCodeFind(NCodeFindQuery(""), words: words) == nil)
        #expect(throws: NCodeFindProblem.self) { try find(NCodeFindQuery("add(", isPattern: true)) }
        #expect(try count("add(", NCodeFindQuery("add(")).total == 1)
        #expect(NCodeFindQuery("a", replacement: "b").finds(as: NCodeFindQuery("a")))
        #expect(!NCodeFindQuery("a", matchesCase: true).finds(as: NCodeFindQuery("a")))
    }

    @Test("the signs of a language belong to its words")
    func languages() throws {
        let query = NCodeFindQuery("foo", wholeWords: true)
        let text = NCodeFindText("$foo foo")
        #expect(try NCodeFind(query, words: NCodeWords(.php))?.all(in: text, limit: limit).matches.count == 1)
        #expect(try NCodeFind(query, words: words)?.all(in: text, limit: limit).matches.count == 2)
    }

    @Test("a short selection in one line is looked for, its signs as themselves")
    func selections() {
        let read = { NCodeFindQuery.text(ofSelection: $0, isPattern: $1) }
        #expect(read("cart", false) == "cart")
        #expect(read("", false) == nil)
        #expect(read("a\nb", false) == nil)
        #expect(read("a\r\nb", false) == nil)
        #expect(read(String(repeating: "x", count: 501), false) == nil)
        #expect(read("a.b(c)", true) == "a\\.b\\(c\\)")
    }

    @Test("the counter says which match is selected, and stops at 10000")
    func counter() throws {
        let query = NCodeFindQuery("ab")
        #expect(try count("ab ab ab", query, selection: 3..<5).words == "2/3")
        #expect(try count("ab ab ab", query, selection: 1..<1).words == "3 results")
        #expect(try count("ab", query).words == "1 result")
        #expect(try count("b", query).words == "0 results")
        let many = String(repeating: "a", count: 50)
        #expect(try count(many, NCodeFindQuery("a"), selection: 0..<1, most: 10).words == "1/10+")
        #expect(try count(many, NCodeFindQuery("a"), selection: 30..<31, most: 10).words == "10+")
        #expect(try count(many, NCodeFindQuery("a"), most: 50).isCut == false)
    }

    @Test("Select All Occurrences takes the selection as it is, or the word at the caret")
    func occurrences() throws {
        func found(_ text: String, _ selection: Range<Int>, most: Int = 1000) throws -> NCodeOccurrences {
            try NCodeOccurrences(of: selection, in: NCodeFindText(text), words: words, most: most, limit: limit)
        }
        #expect(try found("cart Cart cart carts", 5..<9) == .found([5..<9], main: 0))
        #expect(try found("cart Cart cart carts", 10..<14) == .found([0..<4, 10..<14, 15..<19], main: 1))
        #expect(try found("cart carts cart", 1..<1) == .found([0..<4, 11..<15], main: 0))
        #expect(try found("   ", 1..<1) == .none)
        #expect(try found("a a a a", 0..<1, most: 2) == .tooMany)
        #expect(try found("a\nb a\nb", 0..<3) == .found([0..<3, 4..<7], main: 0))
    }

    @Test("Next goes round, and Previous too")
    func steps() throws {
        let (text, find) = (NCodeFindText("ab xx ab"), try find(NCodeFindQuery("ab")))
        #expect(try find.first(from: 1, in: text, limit: limit)?.range == 6..<8)
        #expect(try find.first(from: 7, in: text, limit: limit)?.range == 0..<2)
        #expect(try find.last(before: 6, in: text, limit: limit)?.range == 0..<2)
        #expect(try find.last(before: 0, in: text, limit: limit)?.range == 6..<8)
        #expect(try self.find(NCodeFindQuery("zz")).first(from: 0, in: text, limit: limit) == nil)
        let lines = NCodeFindText("ab\ncd ab\n\nab")
        let pattern = try self.find(NCodeFindQuery("^\\w+", isPattern: true))
        #expect(try pattern.last(before: 11, in: lines, limit: limit)?.range == 3..<5)
        #expect(try pattern.last(before: 3, in: lines, limit: limit)?.range == 0..<2)
        #expect(try pattern.last(before: 0, in: lines, limit: limit)?.range == 10..<12)
    }

    @Test("an empty match is left behind by Next and Previous")
    func empties() throws {
        let (text, find) = (NCodeFindText("a\nb\nc"), try find(NCodeFindQuery("^", isPattern: true)))
        #expect(try find.all(in: text, limit: limit).matches.map(\.range) == [0..<0, 2..<2, 4..<4])
        #expect(try find.first(from: 2, in: text, not: 2..<2, limit: limit)?.range == 4..<4)
        #expect(try find.first(from: 4, in: text, not: 4..<4, limit: limit)?.range == 0..<0)
        #expect(try find.last(before: 2, in: text, not: 2..<2, limit: limit)?.range == 0..<0)
        #expect(try find.last(before: 0, in: text, not: 0..<0, limit: limit)?.range == 4..<4)
    }

    @Test("Replace changes the selected match and goes on; without one it only goes there")
    func replacing() throws {
        let find = try find(NCodeFindQuery("ab", replacement: "x"))
        let text = NCodeFindText("ab ab é ab")
        func step(_ selection: Range<Int>) throws -> NCodeReplacing? {
            try find.replacing(selection, in: text, limit: limit)
        }
        #expect(try step(1..<1) == NCodeReplacing(change: nil, next: 3..<5))
        #expect(try step(0..<2) == NCodeReplacing(change: NCodeChange(0..<2, "x"), next: 3..<5))
        #expect(try step(8..<10) == NCodeReplacing(change: NCodeChange(8..<10, "x"), next: 0..<2))
        let one = try #require(try find.replacing(0..<2, in: NCodeFindText("ab"), limit: limit))
        #expect(one == NCodeReplacing(change: NCodeChange(0..<2, "x"), next: nil))
        #expect(try find.replacing(0..<0, in: NCodeFindText("c"), limit: limit) == nil)
        // "e" is in "é", and stays there.
        let inside = try self.find(NCodeFindQuery("e", replacement: "x"))
        #expect(try inside.replacing(6..<7, in: text, limit: limit)?.change == nil)
        #expect(try inside.replacingAll(in: text, limit: limit).isEmpty)
    }

    @Test("what is excluded stays, and what follows it is still found")
    func excluded() throws {
        var find = try find(NCodeFindQuery("\\s?ab", replacement: "x", isPattern: true))
        find.excluded = [2..<5]
        let text = NCodeFindText("ab ab ab")
        #expect(try find.all(in: text, limit: limit).matches.map(\.range) == [0..<2, 5..<8])
        #expect(try find.replacingAll(in: text, limit: limit).count == 2)
        #expect(try find.first(from: 2, in: text, limit: limit)?.range == 5..<8)
    }
}
