import CoreText
import Testing

@testable import NibtreeUI

/// The same cases as ui/web `logic/highlight.test.ts`.
@Suite("HighlightParts")
struct HighlightPartsTests {
    @Test("cuts text into plain and matched parts")
    func parts() {
        #expect(
            NHighlightParts.parts("cart.ts", ranges: [0..<2]) == [
                .init(text: "ca", match: true), .init(text: "rt.ts", match: false),
            ])
    }

    @Test("merges overlapping and unsorted ranges, clipped to the text")
    func merged() {
        #expect(NHighlightParts.merged([4..<6, 0..<2, 1..<3, 5..<99], length: 7) == [0..<3, 4..<7])
        #expect(NHighlightParts.merged([-5..<0, 3..<3], length: 7) == [])
    }

    @Test("keeps plain text whole without matches")
    func plain() {
        #expect(NHighlightParts.parts("main", ranges: []) == [.init(text: "main", match: false)])
        #expect(NHighlightParts.parts("", ranges: []) == [.init(text: "", match: false)])
    }

    @Test("counts UTF-16 units like the web's string indices")
    func utf16() {
        #expect(
            NHighlightParts.parts("a😀b", ranges: [1..<3]) == [
                .init(text: "a", match: false), .init(text: "😀", match: true), .init(text: "b", match: false),
            ])
    }
}

/// One line of a highlighted text (`NHighlightText.line`).
@MainActor
@Suite("Highlighted line")
struct HighlightLineTests {
    private func rich(_ text: String, mono: Bool = false, marks: Bool = false) -> NPaletteRich {
        NPaletteRich(
            pieces: [NPaletteRich.Piece(text: text, ranges: [0..<2], dim: false)], size: 13, mono: mono, marks: marks)
    }

    @Test("marked letters are as wide as the others, bold ones are not")
    func widths() {
        let plain = NPaletteRich(pieces: [NPaletteRich.Piece(text: "mmmm", ranges: [], dim: false)], size: 13)
        #expect(rich("mmmm", marks: true).layout(width: nil).width == plain.layout(width: nil).width)
        #expect(rich("mmmm").layout(width: nil).width != plain.layout(width: nil).width)
        let code = (rich("iiii", mono: true, marks: true), rich("mmmm", mono: true, marks: true))
        #expect(abs(code.0.layout(width: nil).width - code.1.layout(width: nil).width) < 0.01)
    }

    @Test("a line that begins with an Arabic letter begins at the left")
    func direction() {
        let line = rich("\u{645}\u{631} cart", marks: true).layout(width: nil).line
        let last = CTLineGetOffsetForStringIndex(line, 7, nil)
        #expect(last > CTLineGetOffsetForStringIndex(line, 3, nil))
        #expect(abs(last - CTLineGetTypographicBounds(line, nil, nil, nil)) < 0.5)
    }
}
