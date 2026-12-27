import Testing

@testable import NibtreeCode

/// Texts with their carets marked: `|` is a caret and `[...]` a selection, whose head is at its end.
enum MarkedText {
    static func read(_ marked: String) -> (text: String, carets: NCodeCarets) {
        var (units, carets, anchor): ([UInt16], [NCodeCaret], Int) = ([], [], 0)
        for unit in marked.utf16 {
            switch unit {
            case UInt16(ascii: "|"): carets.append(NCodeCaret(units.count))
            case UInt16(ascii: "["): anchor = units.count
            case UInt16(ascii: "]"): carets.append(NCodeCaret(anchor..<units.count))
            default: units.append(unit)
            }
        }
        return (String(decoding: units, as: UTF16.self), NCodeCarets(carets))
    }

    static func write(_ units: [UInt16], _ carets: NCodeCarets) -> String {
        var units = units
        for caret in carets.all.reversed() {
            guard !caret.isEmpty else {
                units.insert(UInt16(ascii: "|"), at: caret.head)
                continue
            }
            units.insert(UInt16(ascii: "]"), at: caret.range.upperBound)
            units.insert(UInt16(ascii: "["), at: caret.range.lowerBound)
        }
        return String(decoding: units, as: UTF16.self)
    }

    static func edits(
        _ marked: String, _ language: NCodeLanguage = .ts, _ indent: NCodeIndent = NCodeIndent()
    ) -> NCodeEdits {
        let (text, carets) = read(marked)
        return NCodeEdits(text, carets: carets, language: language, indent: indent)
    }

    /// What a command leaves; nil when it does nothing.
    static func after(
        _ marked: String, _ language: NCodeLanguage = .ts, _ indent: NCodeIndent = NCodeIndent(),
        _ make: (NCodeEdits) -> NCodeEdit?
    ) -> String? {
        let edits = edits(marked, language, indent)
        return make(edits).map { write($0.changes.applied(to: edits.text), $0.carets) }
    }
}

/// The edits of CodeMirror's keys, with one caret and with several.
@Suite("Code edits")
struct CodeEditsTests {
    private func after(
        _ marked: String, _ language: NCodeLanguage = .ts, _ indent: NCodeIndent = NCodeIndent(),
        _ make: (NCodeEdits) -> NCodeEdit?
    ) -> String? {
        MarkedText.after(marked, language, indent, make)
    }

    @Test("Tab indents the lines of the selection, and Shift+Tab takes that back")
    func indentation() {
        #expect(after("a|b") { $0.indented() } == "  a|b")
        #expect(after("[a\nb]\nc") { $0.indented() } == "  [a\n  b]\nc")
        #expect(after("[a\n]b") { $0.indented() } == "  [a\n]b")
        #expect(after("    a|") { $0.outdented() } == "  a|")
        #expect(after("\ta|") { $0.outdented() } == "  a|")
        #expect(after(" |a") { $0.outdented() } == "|a")
        #expect(after("a|") { $0.outdented() } == nil)
        #expect(after("a|b|\nc|") { $0.indented() } == "  a|b|\n  c|")
    }

    @Test("tabs or four spaces, when the app says so")
    func otherIndent() {
        let tabs = NCodeIndent(size: 4, tabSize: 4, usesTabs: true)
        #expect(after("a|b", .ts, tabs) { $0.indented() } == "\ta|b")
        #expect(after("\t\ta|", .ts, tabs) { $0.outdented() } == "\ta|")
        #expect(after("\tif {|", .ts, tabs) { $0.newline() } == "\tif {\n\t\t|")
        let four = NCodeIndent(size: 4, tabSize: 4)
        #expect(after("a|", .ts, four) { $0.indented() } == "    a|")
        #expect(after("    f({|})", .ts, four) { $0.newline() } == "    f({\n        |\n    })")
    }

    @Test("Backspace takes a step of the space before a line")
    func backspace() {
        func step(_ words: String, _ indent: NCodeIndent = NCodeIndent(size: 4)) -> Int? {
            indent.step(before: Array(words.utf16))
        }
        #expect(step("        ") == 4 && step("      ") == 2 && step(" ") == 1)
        #expect(step("\t") == 1 && step("\t  ") == 2 && step("\t\t") == 1)
        #expect(step("  a ") == nil && step("") == nil)
    }

    @Test("Return keeps the indentation, goes deeper after a bracket and opens a pair")
    func returns() {
        #expect(after("  a|b") { $0.newline() } == "  a\n  |b")
        #expect(after("  a|  b") { $0.newline() } == "  a\n  |b")
        #expect(after("if (a) {|") { $0.newline() } == "if (a) {\n  |")
        #expect(after("  f({|})") { $0.newline() } == "  f({\n    |\n  })")
        #expect(after("a {|", .plain) { $0.newline() } == "a {\n|")
        #expect(after("if a:|", .python) { $0.newline() } == "if a:\n  |")
        #expect(after("  |") { $0.newline() } == "\n  |")
        #expect(after("  a|b\nc") { $0.newline(below: true) } == "  ab\n  |\nc")
        #expect(after("|") { $0.newline() } == "\n|")
        #expect(after("  a|b|c\nd|") { $0.newline() } == "  a\n  |b\n  |c\nd\n|")
        // Both take the space before them, which can go once.
        #expect(after("  |  |x") { $0.newline() } != nil)
    }

    @Test("lines move, are copied and are deleted")
    func lines() {
        #expect(after("a|\nb") { $0.moved(down: true) } == "b\na|")
        #expect(after("a\n|b") { $0.moved(down: false) } == "|b\na")
        #expect(after("a|") { $0.moved(down: true) } == nil)
        #expect(after("|a") { $0.moved(down: false) } == nil)
        #expect(after("a|\nb") { $0.copied(down: true) } == "a\na|\nb")
        #expect(after("a|\nb") { $0.copied(down: false) } == "a|\na\nb")
        #expect(after("abc|\nd\ne") { $0.deleted() } == "d|\ne")
        #expect(after("a\nb|") { $0.deleted() } == "a|")
        #expect(after("|") { $0.deleted() } == nil)
    }

    @Test("a line with two carets is moved, copied and deleted once")
    func linesOfSeveral() {
        #expect(after("a|b|\nc\nd|\ne") { $0.moved(down: true) } == "c\na|b|\ne\nd|")
        #expect(after("a\nb|\nc|\nd") { $0.moved(down: false) } == "b|\nc|\na\nd")
        #expect(after("a|\nb\nc|") { $0.moved(down: true) } == "b\na|\nc|")
        #expect(after("a|b|\nc\nd|") { $0.copied(down: true) } == "ab\na|b|\nc\nd\nd|")
        #expect(after("a|b|\nc\nd|\nef") { $0.deleted() } == "c|\ne|f")
    }

    @Test("Cmd+/ comments and uncomments")
    func comments() {
        #expect(after("  a|") { $0.commented() } == "  // a|")
        #expect(after("  // a|") { $0.commented() } == "  a|")
        #expect(after("[a\n\n  b]") { $0.commented() } == "// [a\n\n//   b]")
        #expect(after("a|", .python) { $0.commented() } == "# a|")
        #expect(after("a|", .css) { $0.commented() } == "/* a| */")
        #expect(after("/* a| */", .css) { $0.commented() } == "a|")
        #expect(after("a|", .json) { $0.commented() } == nil)
        #expect(after("a|b|\nc\n  d|") { $0.commented() } == "// a|b|\nc\n  // d|")
        #expect(after("// a|\nb|") { $0.commented() } == "// // a|\n// b|")
        #expect(after("a|b|\n\nc|", .html) { $0.commented() } == "<!-- a|b| -->\n\n<!-- c| -->")
    }

    @Test("a block comment goes around the selection, and off again")
    func blockComments() {
        #expect(after("a [b] c") { $0.blockCommented() } == "a /* [b] */ c")
        #expect(after("a /* [b] */ c") { $0.blockCommented() } == "a [b] c")
        #expect(after("a [/* b */] c") { $0.blockCommented() } == "a [b] c")
        #expect(after("[a] [b]") { $0.blockCommented() } == "/* [a] */ /* [b] */")
        #expect(after("a|", .python) { $0.blockCommented() } == nil)
        #expect(after("a|b") { $0.blockCommented() } == "a|/*  */b")
    }

    @Test("words take the place of all selections")
    func typing() {
        #expect(after("a|\nb|\n[cd]") { $0.carets.typed("é🌳") } == "aé🌳|\nbé🌳|\né🌳|")
        #expect(after("e|\ne|") { $0.carets.typed("é", back: 1) } == "é|\né|")
    }
}
