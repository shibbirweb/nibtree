import CoreGraphics
import NibtreeTokens
import Testing

@testable import NibtreeUI

/// CodeView.svelte's lines, its box and when it scrolls. The colors are in CodeHighlightTests.
@Suite("CodeView")
@MainActor
struct CodeViewTests {
    private func look(
        _ source: String, lineNumbers: Bool = true, maxHeight: NCodeHeight = .large
    ) -> NCodeViewLook {
        NCodeViewLook(source: source, language: .plain, lineNumbers: lineNumbers, maxHeight: maxHeight)
    }

    private func near(_ value: CGFloat, _ expected: CGFloat) -> Bool {
        abs(value - expected) < 0.02
    }

    private func rows(_ count: Int) -> String {
        Array(repeating: "row", count: count).joined(separator: "\n")
    }

    @Test("every newline starts a line, and an empty text is one empty line")
    func lines() {
        #expect(NCodeLines.editor("a\nb", tabSize: 4) == ["a", "b"])
        #expect(NCodeLines.editor("a\n", tabSize: 4) == ["a", ""])
        #expect(NCodeLines.editor("a\r\n\rb", tabSize: 4) == ["a", "", "b"])
        #expect(NCodeLines.editor("", tabSize: 4) == [""])
        #expect(NCodeLines.editor("\ta", tabSize: 4) == ["    a"])
    }

    @Test("the box is its lines, CodeMirror's padding and the border")
    func size() {
        let line = GMFontSize.code * 1.5
        #expect(near(look("").boxSize(width: 300).height, line + 10))
        #expect(near(look("a\nb").boxSize(width: 300).height, 2 * line + 10))
        #expect(look("a").boxSize(width: 300).width == 300)
    }

    @Test("the numbers' column is at least 20 points and grows with the digits")
    func gutter() {
        #expect(look("a", lineNumbers: false).gutter == 0)
        #expect(look("a").gutter == 20)
        #expect(near(look(rows(1000)).gutter, 4 * NCodePage.advance + 8))
    }

    @Test("the code stops growing at its height and scrolls past it")
    func heights() {
        let tall = look(rows(60), maxHeight: .small)
        #expect(tall.boxSize(width: 300).height == GMCodeHeight.small + 2)
        #expect(tall.overflows(tall.boxSize(width: 300)))
        let free = look(rows(60), maxHeight: .none)
        #expect(!free.overflows(free.boxSize(width: 300)))
        let short = look(rows(3))
        #expect(!short.overflows(short.boxSize(width: 300)))
    }

    @Test("a line wider than the box scrolls")
    func wide() {
        let wide = look(String(repeating: "wide ", count: 40), maxHeight: .none)
        #expect(wide.overflows(wide.boxSize(width: 200)))
        #expect(!wide.overflows(wide.boxSize(width: nil)))
    }

    @Test("chunks hold every line once and are as tall as the page")
    func chunks() {
        let long = look(rows(450))
        #expect(long.chunks == [0..<200, 200..<400, 400..<450])
        #expect(near(long.chunks.map(long.height).reduce(0, +), long.pageSize.height))
        #expect(look("").chunks == [0..<1])
    }
}
