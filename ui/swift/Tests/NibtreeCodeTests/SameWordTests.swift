import NibtreeCode
import Testing

/// The rules of `highlightSelectionMatches` in `@codemirror/search`.
@Suite("The same word")
struct SameWordTests {
    private func found(
        _ text: String, _ caret: NCodeCaret, _ matching: NCodeMatching = .word, in range: Range<Int>? = nil,
        language: NCodeLanguage = .plain
    ) -> [Range<Int>] {
        let source = NCodeSource(text, of: language)
        return source.matches(
            of: NCodeCarets(caret), matching, words: NCodeWords(language), in: range ?? 0..<source.length)
    }

    @Test("the whole word at the caret, itself too, wherever the caret touches it")
    func words() {
        let text = "cat cats cat, a_cat\ncat"
        for place in [0, 2, 3, 10] {
            #expect(found(text, NCodeCaret(place)) == [0..<3, 9..<12, 20..<23])
        }
        #expect(found("a  b", NCodeCaret(2)).isEmpty)
        #expect(found("$a a $a", NCodeCaret(1), language: .php) == [0..<2, 5..<7])
        #expect(found("$a a $a", NCodeCaret(1)) == [1..<2, 3..<4, 6..<7])
    }

    @Test("only a selection without the setting for words")
    func setting() {
        #expect(found("cat cat", NCodeCaret(1), .selection).isEmpty)
        #expect(found("cat cat", NCodeCaret(0..<3), .selection) == [4..<7])
    }

    @Test("a selection finds its text anywhere else, also inside words")
    func selection() {
        #expect(found("cat cats, scat", NCodeCaret(0..<3)) == [4..<7, 11..<14])
        #expect(found("aaaaa", NCodeCaret(1..<3)) == [])
        #expect(found("a a a", NCodeCaret(0..<1)) == [2..<3, 4..<5])
    }

    @Test("not with several carets, a long selection or more than 100 in view")
    func limits() {
        let source = NCodeSource("cat cat cat", of: .plain)
        let two = NCodeCarets([NCodeCaret(0), NCodeCaret(5)])
        #expect(source.matches(of: two, .word, words: NCodeWords(.plain), in: 0..<11).isEmpty)
        let long = String(repeating: "x", count: 201)
        #expect(found(long + " " + long, NCodeCaret(0..<201)).isEmpty)
        #expect(found(long + " " + long, NCodeCaret(1)).count == 2)
        let many = { (count: Int) in String(repeating: "cat ", count: count) }
        #expect(found(many(100), NCodeCaret(1)).count == 100)
        #expect(found(many(102), NCodeCaret(1)).isEmpty)
        #expect(found(many(102), NCodeCaret(1), in: 0..<100).count == 25)
    }

    @Test("a part of a text knows what is beside it")
    func parts() {
        #expect(found("cat xcat catx", NCodeCaret(1), in: 5..<12).isEmpty)
        #expect(found("cat xcat cat", NCodeCaret(1), in: 9..<12) == [9..<12])
    }
}
