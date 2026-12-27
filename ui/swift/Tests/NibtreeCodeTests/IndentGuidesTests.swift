import NibtreeCode
import Testing

/// `src/lib/editor/indentGuides.test.ts`.
@Suite("Indent guides")
struct IndentGuidesTests {
    private func levels(_ text: String, tabSize: Int = 4, step: Int = 4, of lines: Range<Int>? = nil) -> [Int] {
        let source = NCodeSource(text, of: .plain)
        return NCodeGuides.levels(
            of: lines ?? 0..<source.starts.count, lineCount: source.starts.count, step: step
        ) { source.leadColumns(ofLine: $0, tabSize: tabSize) }
    }

    private func columns(_ line: String) -> Int? {
        NCodeSource(line, of: .plain).leadColumns(ofLine: 0, tabSize: 4)
    }

    @Test("the space before a line counts in columns, a tab to the next stop")
    func width() {
        #expect(columns("    a") == 4)
        #expect(columns("\ta") == 4)
        #expect(columns("  \ta") == 4)
        #expect(columns("a") == 0)
        #expect(columns("   ") == nil)
        #expect(columns("") == nil)
        #expect(columns(String(repeating: " ", count: 170) + "a") == 170)
    }

    @Test("one guide for each step that is begun")
    func steps() {
        #expect(NCodeGuides.levels(columns: 0, step: 4) == 0)
        #expect(NCodeGuides.levels(columns: 4, step: 4) == 1)
        #expect(NCodeGuides.levels(columns: 6, step: 4) == 2)
        #expect(NCodeGuides.levels(columns: 8, step: 2) == 4)
    }

    @Test("guides go on through the blank lines of a block")
    func blank() {
        #expect(NCodeGuides.blank(above: 2, below: 2) == 2)
        #expect(NCodeGuides.blank(above: 0, below: 1) == 1)
        #expect(NCodeGuides.blank(above: 1, below: 0) == 1)
        #expect(NCodeGuides.blank(above: nil, below: 1) == 0)
        #expect(NCodeGuides.blank(above: 1, below: nil) == 0)
    }

    @Test("the guides of a block")
    func block() {
        let code = "function a() {\n    if (x) {\n        b();\n\n        c();\n    }\n\n}\n"
        #expect(levels(code) == [0, 1, 2, 2, 2, 1, 1, 0, 0])
        #expect(levels("a:\n  b:\n    c: 1", step: 2) == [0, 1, 2])
    }

    @Test("blank lines at the edges look past them, but no more than 200 lines")
    func edges() {
        #expect(levels("{\n    a();\n\n\n    b();\n}", of: 2..<4) == [1, 1])
        let far = { (count: Int) in "    a\n" + String(repeating: "\n", count: count) + "    b" }
        #expect(levels(far(150), of: 1..<2) == [1])
        #expect(levels(far(250), of: 1..<2) == [0])
    }

    // MARK: Lines

    private func block(
        _ top: Double, _ levels: Int, isWrapped: Bool = false, height: Double = 10
    ) -> NCodeGuides.Block {
        NCodeGuides.Block(top: top, height: height, levels: levels, isWrapped: isWrapped)
    }

    @Test("blocks that touch have one line for each level")
    func joined() {
        let blocks = [block(0, 0), block(10, 1), block(20, 2), block(30, 2), block(40, 1), block(50, 0)]
        #expect(
            NCodeGuides.runs(blocks, rowHeight: 10) == [
                NCodeGuides.Run(level: 0, top: 10, bottom: 50), NCodeGuides.Run(level: 1, top: 20, bottom: 40),
            ])
    }

    @Test("a wrapped line has guides in its first row only")
    func wrapped() {
        let blocks = [block(0, 1), block(10, 1, isWrapped: true, height: 30), block(40, 1)]
        #expect(
            NCodeGuides.runs(blocks, rowHeight: 10) == [
                NCodeGuides.Run(level: 0, top: 0, bottom: 20), NCodeGuides.Run(level: 0, top: 40, bottom: 50),
            ])
    }

    @Test("a guide ends where the blocks do not touch")
    func gap() {
        #expect(NCodeGuides.runs([block(0, 1), block(25, 1)], rowHeight: 10).count == 2)
    }
}
