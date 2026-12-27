import NibtreeCode
import Testing

/// `src/lib/editor/stickyScope.test.ts`, with lines from 0.
@Suite("Sticky scroll")
struct StickyScopeTests {
    private typealias Scope = NCodeSticky.Scope

    private func text(_ lines: [String]) -> (Int) -> [UInt16] {
        { line in lines.indices.contains(line) ? Array(lines[line].utf16) : [] }
    }

    private func sticky(_ text: String, top: Int, _ language: NCodeLanguage) -> [Int] {
        var folding = NCodeFolding()
        // The line right below decides alone here.
        return folding.sticky(
            top: top, below: { _ in top }, of: NCodeSource(text, of: language), language, tabSize: 4)
    }

    @Test("pins the first line of each open scope, outermost first")
    func nested() {
        let text = text(["a {", "  b {", "    c", "  }", "}"])
        let scopes = [Scope(start: 0, end: 4), Scope(start: 1, end: 3)]
        #expect(NCodeSticky.headers(scopes, top: 2, text: text) == [0, 1])
        // One that begins on the top line is on the screen already.
        #expect(NCodeSticky.headers(scopes, top: 1, text: text) == [0])
        #expect(NCodeSticky.headers(scopes, top: 4, text: text) == [0])
        #expect(NCodeSticky.headers(scopes, top: 5, text: text) == [])
    }

    @Test("names an Allman block by the line before its brace")
    func allman() {
        #expect(NCodeSticky.onlyOpens(Array("  {".utf16)))
        #expect(!NCodeSticky.onlyOpens(Array("{ x".utf16)))
        #expect(!NCodeSticky.onlyOpens(Array("  ".utf16)))
        let text = text(["void main()", "", "{", "  run();", "}"])
        #expect(NCodeSticky.headers([Scope(start: 2, end: 4)], top: 3, text: text) == [0])
    }

    @Test("pins five lines at most")
    func most() {
        let scopes = (0..<8).map { Scope(start: $0, end: 19) }
        #expect(NCodeSticky.headers(scopes, top: 9) { _ in [120] } == [0, 1, 2, 3, 4])
    }

    @Test("decides with the line under the pinned ones")
    func below() {
        let scopes = { (line: Int) in (2...8).contains(line) ? [Scope(start: 1, end: 8)] : [] }
        let lines = { (top: Int) in
            NCodeSticky.lines(top: top, scopes: scopes, below: { top + $0 }, text: { _ in [120] })
        }
        #expect(lines(4) == [1])
        #expect(lines(8) == [])
    }

    @Test("finds scopes by indentation without a grammar")
    func indentation() {
        let source = NCodeSource("root:\n  child:\n\n    leaf: 1\n  other: 2", of: .plain)
        let scopes = { (line: Int) in
            NCodeSticky.byIndent(line, lineCount: 5) { source.leadColumns(ofLine: $0, tabSize: 4) }
        }
        #expect(scopes(3) == [Scope(start: 0, end: 3), Scope(start: 1, end: 3)])
        // A blank line at the top has the indentation of the code below it.
        #expect(scopes(2).map(\.start) == [0, 1])
        #expect(scopes(0) == [])
        #expect(sticky("a\n  b\n    c\n", top: 2, .plain) == [0, 1])
        #expect(sticky("a {\n  b {\n    c\n", top: 2, .kotlin) == [0, 1])
    }

    @Test("finds scopes by Markdown headings")
    func headings() {
        let text = text(["# Title", "## One", "text", "## Two", "### Deep", "text"])
        #expect(NCodeSticky.headingLevel(Array("### Deep".utf16)) == 3)
        #expect(NCodeSticky.headingLevel(Array("#hashtag".utf16)) == 0)
        #expect(NCodeSticky.byHeading(5, text: text).map(\.start) == [0, 3, 4])
        // A heading at the top closes its own level.
        #expect(NCodeSticky.byHeading(3, text: text).map(\.start) == [0])
        #expect(sticky("# A\n\ntext\n## B\nmore\n", top: 4, .md) == [0, 3])
    }

    @Test("uses the blocks that fold")
    func blocks() {
        let code = "class A {\n  run(\n    value,\n  ) {\n    if (value) {\n      go();\n    }\n  }\n}"
        #expect(sticky(code, top: 5, .js) == [0, 1, 4])
        #expect(sticky("<a>\n  <b>\n    c\n  </b>\n</a>\n", top: 2, .html) == [0, 1])
    }

    @Test("uses the bodies of a Python file")
    func python() {
        #expect(sticky("class A:\n    def run(self):\n        x = 1\n        return x\n", top: 3, .python) == [0, 1])
        #expect(sticky("def run(\n    a,\n):\n    return a\n", top: 3, .python) == [0])
    }
}
