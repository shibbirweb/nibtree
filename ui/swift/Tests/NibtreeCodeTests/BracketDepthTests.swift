import NibtreeCode
import Testing

/// `src/lib/editor/bracketDepth.test.ts`, and the depths that are kept for a long text.
@Suite("Bracket depth")
struct BracketDepthTests {
    private func colors(_ text: String, depth: Int = 0) -> [Int?] {
        let units = Array(text.utf16)
        var found: [Int?] = []
        _ = NCodeDepth.walk(
            units, tones: units.map { _ in nil }, from: 0, NCodeDepth.State(depth: depth), in: .go
        ) { found.append($0.color) }
        return found
    }

    @Test("the brackets of a text with their places; angle brackets are none")
    func places() {
        let units = Array("a(b[c]){}<>".utf16)
        var found: [Int] = []
        _ = NCodeDepth.walk(
            units, tones: units.map { _ in nil }, from: 10, NCodeDepth.State(), in: .go
        ) { found.append($0.place) }
        #expect(found == [11, 13, 15, 16, 17, 18])
    }

    @Test("both brackets of a pair have the color of their depth, and the three colors repeat")
    func pairs() {
        #expect(colors("(([]))") == [0, 1, 2, 2, 1, 0])
        #expect(colors("()()") == [0, 0, 0, 0])
        #expect(colors("(((())))") == [0, 1, 2, 0, 0, 2, 1, 0])
        #expect(colors("())", depth: 1) == [1, 1, 0])
    }

    @Test("a closing bracket that nothing opened has no color")
    func stray() {
        #expect(colors(")(") == [nil, 0])
        #expect(colors("())") == [0, 0, nil])
    }

    @Test("lines in the middle are as in the whole text, whatever was asked before")
    func pieces() {
        let line = "f(a[1], { b: '(' }) // )\n{ (\n"
        let source = NCodeSource(String(repeating: line, count: 300) + "})]", of: .ts)
        var whole = NCodeDepths()
        let all = whole.brackets(in: 0..<source.starts.count, of: source, .ts)
        for start in [599, 0, 64, 63, 65, 300, 128] {
            var depths = NCodeDepths()
            for lines in [start..<start + 40, start..<start + 1] {
                let end = lines.upperBound < source.starts.count ? source.starts[lines.upperBound] : source.length + 1
                let expected = all.filter { $0.place >= source.starts[lines.lowerBound] && $0.place < end }
                #expect(depths.brackets(in: lines, of: source, .ts) == expected)
            }
        }
    }

    @Test("a change throws away only what comes after it")
    func change() {
        let source = NCodeSource(String(repeating: "{\n", count: 1000), of: .ts)
        var depths = NCodeDepths()
        _ = depths.brackets(in: 900..<901, of: source, .ts)
        #expect(depths.count == 900 / NCodeDepths.step + 1)
        depths.forget(from: 640)
        #expect(depths.count == 11)
        depths.forget(from: 700)
        #expect(depths.count == 11)
        // The start of a block does not change with its own lines.
        depths.forget(from: 0)
        #expect(depths.count == 1)
        let last = depths.brackets(in: 999..<1000, of: source, .ts).last
        #expect(last?.color == 999 % NCodeDepth.colors)
    }
}
