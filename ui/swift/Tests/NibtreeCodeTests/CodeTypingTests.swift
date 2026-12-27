import NibtreeCode
import Testing

/// What the editor does by itself while somebody types. `|` is a caret and `«...»` a selection, as the texts have
/// brackets of their own.
@Suite("Code typing")
struct CodeTypingTests {
    private func read(_ marked: String) -> (text: String, carets: NCodeCarets) {
        var (units, carets, anchor): ([UInt16], [NCodeCaret], Int) = ([], [], 0)
        for unit in marked.utf16 {
            switch unit {
            case UInt16(ascii: "|"): carets.append(NCodeCaret(units.count))
            case UInt16(ascii: "«"): anchor = units.count
            case UInt16(ascii: "»"): carets.append(NCodeCaret(anchor..<units.count))
            default: units.append(unit)
            }
        }
        return (String(decoding: units, as: UTF16.self), NCodeCarets(carets))
    }

    private func write(_ units: [UInt16], _ carets: NCodeCarets) -> String {
        var units = units
        for caret in carets.all.reversed() {
            guard !caret.isEmpty else {
                units.insert(UInt16(ascii: "|"), at: caret.head)
                continue
            }
            units.insert(UInt16(ascii: "»"), at: caret.range.upperBound)
            units.insert(UInt16(ascii: "«"), at: caret.range.lowerBound)
        }
        return String(decoding: units, as: UTF16.self)
    }

    /// Types signs one after the other, as a person does, and gives what is there then.
    private func typed(
        _ signs: String, into marked: String, _ language: NCodeLanguage = .ts,
        _ indent: NCodeIndent = NCodeIndent(), closes: Bool = true, indents: Bool = true
    ) -> String {
        var (text, carets) = read(marked)
        var closed: [Int] = []
        for sign in signs {
            let source = NCodeSource(text, of: language)
            let units = Array(text.utf16)
            let typed = source.typed(
                String(sign), at: carets, in: language, indent: indent, closed: closed,
                rules: NCodeTypingRules(closesBrackets: closes, indents: indents))
            let edit = typed?.edit ?? carets.typed(String(sign))
            let swaps = edit.changes.swaps { String(decoding: units[$0], as: UTF16.self) }
            closed = NCodeTyped.moved(closed, by: swaps) + (typed?.closed ?? [])
            text = String(decoding: edit.changes.applied(to: units), as: UTF16.self)
            carets = edit.carets
        }
        return write(Array(text.utf16), carets)
    }

    @Test("a bracket gets its other side, only before space, a closer or the end")
    func brackets() {
        #expect(typed("(", into: "f|") == "f(|)")
        #expect(typed("(", into: "f| a") == "f(|) a")
        #expect(typed("(", into: "f|a") == "f(|a")
        #expect(typed("([{", into: "|") == "([{|}])")
        #expect(typed("(", into: "[|]") == "[(|)]")
        #expect(typed("(", into: "|;") == "(|);")
        #expect(typed("(", into: "|,") == "(|,")
        #expect(typed("(", into: "f|", closes: false) == "f(|")
        #expect(typed("(", into: "|", .json) == "(|")
        #expect(typed("(", into: "a|\nb| c") == "a(|)\nb(|) c")
        // One caret where it may not: a sign for all.
        #expect(typed("(", into: "a|\nb|c") == "a(|\nb(|c")
    }

    @Test("typing a closer goes over one that nobody typed, once")
    func over() {
        #expect(typed("(a)", into: "f|") == "f(a)|")
        #expect(typed("(a))", into: "f|") == "f(a))|")
        #expect(typed(")", into: "f(|)") == "f()|)")
        #expect(typed("([])", into: "|") == "([])|")
        #expect(typed("(1)", into: "a|\nb|") == "a(1)|\nb(1)|")
        #expect(typed("x = '🌳'", into: "|") == "x = '🌳'|")
    }

    @Test("a selection gets wrapped and stays selected")
    func wrapping() {
        #expect(typed("(", into: "a «b c» d") == "a («b c») d")
        #expect(typed("\"", into: "«a» «b»") == "\"«a»\" \"«b»\"")
        #expect(typed("(\"", into: "«a»") == "(\"«a»\")")
    }

    @Test("quotes close, but not in a string, behind a word or before one")
    func quotes() {
        #expect(typed("\"", into: "x = |") == "x = \"|\"")
        #expect(typed("\"", into: "x = |a") == "x = \"|a")
        #expect(typed("'", into: "// don|") == "// don'|")
        #expect(typed("\"", into: "x = \"a |") == "x = \"a \"|")
        #expect(typed("'", into: "x = \"a |\"") == "x = \"a '|'\"")
        #expect(typed("\"", into: "x = \"a\"|") == "x = \"a\"\"|")
        #expect(typed("`", into: "|") == "`|`")
        #expect(typed("`", into: "|", .python) == "`|")
        #expect(typed("\"a\"", into: "x = |") == "x = \"a\"|")
    }

    @Test("three quotes and letters before a string, where a language has them")
    func pythonQuotes() {
        #expect(typed("\"\"\"", into: "x = |", .python) == "x = \"\"\"|\"\"\"")
        #expect(typed("\"\"\"a\"", into: "x = |", .python) == "x = \"\"\"a\"\"\"|")
        #expect(typed("f\"", into: "x = |", .python) == "x = f\"|\"")
        #expect(typed("f\"", into: "x = |", .ts) == "x = f\"|")
        #expect(typed("\"\"\"", into: "x = |", .ts) == "x = \"\"\"|")
    }

    @Test("Backspace between a pair takes both, when all carets are between one")
    func backspace() {
        func after(_ marked: String, _ language: NCodeLanguage = .ts) -> String? {
            let (text, carets) = read(marked)
            return NCodeSource(text, of: language).pairDeleted(at: carets, in: language).map {
                write($0.changes.applied(to: Array(text.utf16)), $0.carets)
            }
        }
        #expect(after("f(|)") == "f|")
        #expect(after("(|)\n\"|\"") == "|\n|")
        #expect(after("(|)\na|") == nil)
        #expect(after("(|]") == nil && after("|)") == nil && after("(|") == nil)
        #expect(after("{|}", .css) == "|")
    }

    @Test("a closing bracket goes under the line of its opening one")
    func closers() {
        #expect(typed("}", into: "if (a) {\n  b;\n  |") == "if (a) {\n  b;\n}|")
        #expect(typed("}", into: "  f({\n    a,\n    |", closes: false) == "  f({\n    a,\n  }|")
        #expect(typed("}", into: "if (a) {\n  b;\n  |", indents: false) == "if (a) {\n  b;\n  }|")
        #expect(typed("}", into: "if (a &&\n    b) {\n  c;\n  |") == "if (a &&\n    b) {\n  c;\n}|")
        #expect(typed("}", into: "a {\n  \"}\"\n  // }\n  |") == "a {\n  \"}\"\n  // }\n}|")
        #expect(typed("}", into: "  /* {\n    |") == "  /* {\n    }|")
        #expect(typed("}", into: "{\n  a |") == "{\n  a }|")
        #expect(typed("]", into: "[\n  1\n  |", .json) == "[\n  1\n]|")
        let tabs = NCodeIndent(size: 4, tabSize: 4, usesTabs: true)
        #expect(typed("}", into: "\tif {\n\t\t|", .go, tabs) == "\tif {\n\t}|")
        #expect(typed("}", into: "a {\n  |\n}\nb {\n  |") == "a {\n}|\n}\nb {\n}|")
    }

    @Test("an opening bracket on its own line and the labels of a switch")
    func openers() {
        #expect(typed("{", into: "if (a)\n    |", .cpp) == "if (a)\n{|}")
        #expect(typed("{", into: "{\n  if (a)\n    |", .java) == "{\n  if (a)\n  {|}")
        #expect(typed("case ", into: "switch (a) {\n    |") == "switch (a) {\n  case |")
        #expect(typed("default:", into: "switch (a)\n{\n|", .cpp) == "switch (a)\n{\n  default:|")
        #expect(typed("case", into: "switch a {\n\t|", .go, NCodeIndent(usesTabs: true)) == "switch a {\ncase|")
        #expect(typed("default:", into: "a({\n    |") == "a({\n    default:|")
    }

    @Test("words that end a block, by the lines above")
    func words() {
        #expect(typed("else:", into: "if a:\n    b\n    |", .python) == "if a:\n    b\nelse:|")
        let nested = "if a:\n    if b:\n        c\n    |"
        #expect(typed("else:", into: nested, .python) == "if a:\n    if b:\n        c\n    else:|")
        #expect(typed("except ", into: "try:\n  a\n  |", .python) == "try:\n  a\nexcept |")
        #expect(typed("else:", into: "a = 1\n  |", .python) == "a = 1\n  else:|")
        #expect(typed("end", into: "def a\n  if b\n    c\n  end\n  |", .ruby) == "def a\n  if b\n    c\n  end\nend|")
        #expect(typed("end", into: "a.each do\n  c\n  |", .ruby) == "a.each do\n  c\nend|")
        #expect(typed("else", into: "if ($a) {\n  b();\n}\n  |", .php) == "if ($a) {\n  b();\n}\nelse|")
        #expect(typed("endif", into: "if ($a):\n  b();\n  |", .php) == "if ($a):\n  b();\nendif|")
    }

    @Test("a closing tag goes under its opening one")
    func tags() {
        #expect(typed("</div>", into: "<div>\n  <p>a</p>\n  <br>\n  |", .html) == "<div>\n  <p>a</p>\n  <br>\n</div>|")
        #expect(typed("</", into: "<a>\n  <b c=\">\"/>\n  |", .xml) == "<a>\n  <b c=\">\"/>\n</|")
        #expect(typed("</", into: "x = (\n  <A b={() => 1}>\n    c\n    |", .tsx).hasSuffix("\n  </|"))
        #expect(typed("}", into: "<style>\n  a {\n    |", .html) == "<style>\n  a {\n  }|")
    }

    @Test("a bracket beside the caret and its other side")
    func matching() {
        func match(_ marked: String, _ language: NCodeLanguage = .ts) -> [Int?]? {
            let (text, carets) = read(marked)
            return NCodeBrackets.match(at: carets.main.head, in: NCodeSource(text, of: language))
                .map { [$0.place, $0.other, $0.isMatched ? 1 : 0] }
        }
        #expect(match("(|a)") == [0, 2, 1])
        #expect(match("(a)|") == [2, 0, 1])
        #expect(match("|(a)") == [0, 2, 1])
        #expect(match("(a|)") == [2, 0, 1])
        #expect(match("((|a)") == [1, 3, 1])
        #expect(match("|((a)") == [0, nil, 0])
        #expect(match("(|a}") == [0, 2, 0])
        #expect(match("a|b") == nil && match("|") == nil)
        #expect(match("(|\")\")") == [0, 4, 1])
        #expect(match("(|" + String(repeating: " ", count: 20_000)) == nil)
        #expect(match("[|🌳]", .plain) == [0, 3, 1])
    }
}
