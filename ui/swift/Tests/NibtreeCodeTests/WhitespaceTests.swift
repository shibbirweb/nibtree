import NibtreeCode
import Testing

/// `src/lib/editor/whitespace.test.ts`.
@Suite("White space")
struct WhitespaceTests {
    private static let text = "\tif (a  && b) {   "

    private func shown(_ line: String, _ mode: NCodeWhitespace) -> [String] {
        NCodeSpaces.runs(in: Array(line.utf16), mode).map {
            "\($0.range.lowerBound)-\($0.range.upperBound)\($0.isTab ? "t" : "")"
        }
    }

    @Test("nothing with none")
    func none() {
        #expect(shown(Self.text, .none).isEmpty)
    }

    @Test("every stretch of spaces and each tab with all and selection")
    func all() {
        let all = ["0-1t", "3-4", "6-8", "10-11", "13-14", "15-18"]
        #expect(shown(Self.text, .all) == all)
        #expect(shown(Self.text, .selection) == all)
    }

    @Test("no single space between words with boundary")
    func boundary() {
        #expect(shown(Self.text, .boundary) == ["0-1t", "6-8", "15-18"])
        #expect(shown(" a b", .boundary) == ["0-1"])
        #expect(shown("a\tb", .boundary) == ["1-2t"])
    }

    @Test("only what ends the line with trailing")
    func trailing() {
        #expect(shown(Self.text, .trailing) == ["15-18"])
        #expect(shown("  \t ", .trailing) == ["0-2", "2-3t", "3-4"])
        #expect(shown("code", .trailing).isEmpty)
    }

    @Test("only spaces and tabs, not the no-break space")
    func others() {
        #expect(shown("a\u{A0}\u{A0}b\u{A0}", .all).isEmpty)
        #expect(shown("", .all).isEmpty)
    }

    @Test("the parts inside each selection, in the order of the text")
    func clipped() {
        let runs = NCodeSpaces.runs(in: Array("a    b c".utf16), .selection)
        #expect(
            NCodeSpaces.clipped(runs, from: 100, to: [102..<107]) == [
                NCodeSpaces(102..<105, isTab: false), NCodeSpaces(106..<107, isTab: false),
            ])
        #expect(NCodeSpaces.clipped(runs, from: 100, to: [0..<50]).isEmpty)
        #expect(
            NCodeSpaces.clipped(runs, from: 100, to: [100..<102, 104..<120]) == [
                NCodeSpaces(101..<102, isTab: false), NCodeSpaces(104..<105, isTab: false),
                NCodeSpaces(106..<107, isTab: false),
            ])
    }
}
