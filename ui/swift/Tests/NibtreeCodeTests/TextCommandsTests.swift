import Testing

@testable import NibtreeCode

/// The cases of `src/lib/editor/textCommands.test.ts`, then what several carets, the clipboard and occurrences do.
@Suite("Text commands")
struct TextCommandsTests {
    private func after(
        _ marked: String, _ language: NCodeLanguage = .plain, _ make: (NCodeEdits) -> NCodeEdit?
    ) -> String? {
        MarkedText.after(marked, language, NCodeIndent(), make)
    }

    @Test("Duplicate copies the line below, or the selection after itself")
    func duplicate() {
        #expect(after("one\ntw|o\nthree") { $0.duplicated() } == "one\ntwo\ntw|o\nthree")
        #expect(after("a [bc] d") { $0.duplicated() } == "a bc[bc] d")
        #expect(after("a|\nb|") { $0.duplicated() } == "a\na|\nb\nb|")
        #expect(after("a|b|") { $0.duplicated() } == "ab\na|b\nab|")
    }

    @Test("Join Lines leaves one space, none next to a blank line")
    func join() {
        #expect(after("if (a) {|  \n    run();\n}") { $0.joined() } == "if (a) {| run();\n}")
        #expect(after("[a\n  b\n  c]\nd") { $0.joined() } == "[a b c]\nd")
        #expect(after("a|\n\nb") { $0.joined() } == "a|\nb")
        #expect(after("a\nb|") { $0.joined() } == nil)
        #expect(after("a|x\nb|\nc") { $0.joined() } == "ax| b| c")
        #expect(after("[a\n   \nb]") { $0.joined() } == "[ab]")
    }

    @Test("Toggle Case")
    func toggleCase() {
        #expect(after("x [Hello] y") { $0.caseToggled() } == "x [HELLO] y")
        #expect(after("x [HELLO] y") { $0.caseToggled() } == "x [hello] y")
        #expect(after("let va|lue = 1") { $0.caseToggled() } == "let VA|LUE = 1")
        #expect(after("[straße]") { $0.caseToggled() } == "[STRASSE]")
        #expect(after("[123]") { $0.caseToggled() } == nil)
        #expect(after("grö|ße a|") { $0.caseToggled() } == "GRÖ|SSE A|")
        // Two carets in one word.
        #expect(after("va|l|ue") { $0.caseToggled() }?.filter { $0 != "|" } == "VALUE")
    }

    @Test("Sort Lines goes by the units of the lines")
    func sort() {
        #expect(after("z\n[c\na\nb]\ny") { $0.sorted() } == "z\n[a\nb\nc]\ny")
        #expect(after("[b\na\n]c") { $0.sorted() } == "[a\nb]\nc")
        #expect(after("b\nB\na|") { $0.sorted() } == "[B\na\nb]")
        #expect(after("[a\nb]") { $0.sorted() } == nil)
        // JavaScript compares surrogates, which come before U+FF01.
        #expect(after("\u{FF01}\n🌳|") { $0.sorted() } == "[🌳\n\u{FF01}]")
        #expect(after("[b\na]\nx\n[d\nc]") { $0.sorted() } == "[a\nb]\nx\n[c\nd]")
    }

    @Test("columns count letters, and a tab up to its stop")
    func columns() {
        let line = Array("a\t🌳e\u{301}x".utf16)
        #expect(NCodeColumns.count(line, tabSize: 4) == 7)
        #expect((0...8).map { NCodeColumns.place($0, in: line, tabSize: 4) } == [0, 1, 2, 2, 2, 4, 6, 7, nil])
    }

    @Test("Select Next Occurrence takes the word, then the next ones, and goes round")
    func occurrences() {
        func next(_ marked: String, _ language: NCodeLanguage = .plain) -> String? {
            let edits = MarkedText.edits(marked, language)
            return edits.nextOccurrence().map { MarkedText.write(edits.text, $0.carets) }
        }
        #expect(next("a cat|, cats, cat") == "a [cat], cats, cat")
        // A whole word was selected, so "cats" is none.
        #expect(next("a [cat], cats, cat") == "a [cat], cats, [cat]")
        #expect(next("a c[at], cats, cat") == "a c[at], c[at]s, cat")
        #expect(next("cat, cats, [cat]") == "[cat], cats, [cat]")
        #expect(next("[cat], cats, [cat]") == nil)
        #expect(next("[cat] [dog]") == nil)
        #expect(next(" | ") == nil)
        #expect(next("gr|ün grün") == "[grün] grün")
        #expect(next("$a| $a", .php) == "[$a] $a")
        let edits = MarkedText.edits("x [x] x")
        #expect(edits.nextOccurrence()?.carets.main == NCodeCaret(2..<3))
        #expect(edits.nextOccurrence()?.place == 5)
    }

    @Test("words are letters, digits and accents of any script")
    func words() {
        func word(_ marked: String, _ language: NCodeLanguage = .plain) -> String? {
            let (text, carets) = MarkedText.read(marked)
            let units = Array(text.utf16)
            return NCodeWords(language).word(at: carets.main.head, in: units)
                .map { String(decoding: units[$0], as: UTF16.self) }
        }
        #expect(word("a.b_1|c") == "b_1c")
        #expect(word("x e\u{301}t|e\u{301} y") == "e\u{301}te\u{301}")
        #expect(word("🌳wo|od🌳") == "wood")
        #expect(word("🌳|") == nil)
        #expect(word("日本|語 x") == "日本語")
        #expect(word("a-b|", .css) == "a-b")
        #expect(word("a-b|") == "b")
        #expect(word("𝒳y|") == "𝒳y")
    }

    @Test("Copy joins the selections, or takes whole lines")
    func copy() {
        let some = MarkedText.edits("[a]b\n[cd]\n|").copied()
        #expect(some.text == "a\ncd" && !some.isWholeLines)
        let lines = MarkedText.edits("a|b|\nc\nd|").copied()
        #expect(lines.text == "ab\nd" && lines.isWholeLines)
        #expect(after("a|b|\nc\nd|") { $0.removed($0.copied().ranges) } == "|c\n|")
        #expect(after("[a]b[c]") { $0.removed($0.copied().ranges) } == "|b|")
    }

    @Test("Paste gives each caret a line when there are as many, else all of it")
    func paste() {
        #expect(after("a|\nb|\nc|") { $0.pasted("1\n2\n3", isWholeLines: false) } == "a1|\nb2|\nc3|")
        #expect(after("a|\nb|") { $0.pasted("1\n2\n3", isWholeLines: false) } == "a1\n2\n3|\nb1\n2\n3|")
        #expect(after("[a]") { $0.pasted("é", isWholeLines: false) } == "é|")
        #expect(after("one\ntw|o") { $0.pasted("x", isWholeLines: true) } == "one\nx\ntw|o")
        #expect(after("a|\nb|") { $0.pasted("x\ny", isWholeLines: true) } == "x\na|\ny\nb|")
        #expect(after("[a]") { $0.pasted("x", isWholeLines: true) } == "x|")
    }
}
