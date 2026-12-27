import NibtreeCode
import Testing

/// `src/lib/editor/activeLine.test.ts` and `ruler.test.ts`.
@Suite("The current line")
struct ActiveLineTests {
    @Test("the lines of the carets while nothing is selected")
    func carets() {
        #expect(NCodeCarets(NCodeCaret(14)).activePlaces == [14])
        #expect(NCodeCarets([NCodeCaret(2), NCodeCaret(25)]).activePlaces == [2, 25])
    }

    @Test("none while anything is selected, so that the selection shows")
    func selections() {
        #expect(NCodeCarets(NCodeCaret(12..<17)).activePlaces.isEmpty)
        #expect(NCodeCarets([NCodeCaret(2), NCodeCaret(12..<17)]).activePlaces.isEmpty)
    }
}

@Suite("The margin line")
struct RulerTests {
    @Test("at the left edge of its column")
    func offset() {
        #expect(abs(NCodeRuler.offset(column: 120, advance: 7.8) - 936) < 0.001)
        #expect(NCodeRuler.offset(column: 0, advance: 7.8) == 0)
        #expect(NCodeRuler.offset(column: -4, advance: 7.8) == 0)
    }
}
