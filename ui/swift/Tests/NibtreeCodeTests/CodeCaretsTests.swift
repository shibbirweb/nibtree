import Testing

@testable import NibtreeCode

/// Several carets and the changes made at them, as CodeMirror's `EditorSelection` and `ChangeSet` have them.
@Suite("Code carets")
struct CodeCaretsTests {
    private func carets(_ ranges: [(Int, Int)], main: Int = 0) -> NCodeCarets {
        NCodeCarets(ranges.map { NCodeCaret(anchor: $0.0, head: $0.1) }, main: main)
    }

    @Test("they are in the order of the text, and the main one stays the main one")
    func order() {
        let sorted = carets([(9, 9), (2, 4), (6, 5)], main: 2)
        #expect(sorted.all.map(\.anchor) == [2, 6, 9])
        #expect(sorted.main == NCodeCaret(anchor: 6, head: 5))
        #expect(sorted.others.map(\.anchor) == [2, 9])
        #expect(carets([]).all == [NCodeCaret(0)])
    }

    @Test("those that touch become one")
    func merging() {
        #expect(carets([(3, 3), (3, 3)]).isSingle)
        // A caret at the end of a selection goes into it, two selections side by side stay two.
        #expect(carets([(1, 3), (3, 3)]).all == [NCodeCaret(1..<3)])
        #expect(carets([(1, 3), (3, 5)]).all.count == 2)
        #expect(carets([(1, 4), (6, 3)]).all == [NCodeCaret(anchor: 6, head: 1)])
        let many = carets([(0, 1), (2, 5), (4, 6), (8, 8)], main: 3)
        #expect(many.all.count == 3)
        #expect(many.main == NCodeCaret(8))
        #expect(carets([(2, 5), (4, 6), (8, 8)], main: 1).main == NCodeCaret(2..<6))
    }

    @Test("one is added or taken away")
    func adding() {
        let two = NCodeCarets(NCodeCaret(5)).adding(NCodeCaret(2))
        #expect(two.main == NCodeCaret(2))
        #expect(two.adding(NCodeCaret(9), isMain: false).main == NCodeCaret(2))
        #expect(two.removing(at: 2) == NCodeCarets(NCodeCaret(5)))
        #expect(two.removing(at: 3) == nil)
        #expect(NCodeCarets(NCodeCaret(5)).removing(at: 5) == nil)
        #expect(two.clamped(to: 3).all == [NCodeCaret(2), NCodeCaret(3)])
    }

    @Test("a place stays on its text, before or behind what is put in there")
    func places() {
        let changes = NCodeChanges([
            NCodeChange(at: 2, "ab"), NCodeChange(4..<6, "x"), NCodeChange(8..<10, ""), NCodeChange(at: 10, "yz"),
        ])
        #expect([0, 2, 3, 4, 5, 6, 8, 9, 10, 11].map { changes.moved($0) } == [0, 2, 5, 6, 6, 7, 9, 9, 9, 12])
        let after = [0, 2, 3, 4, 5, 6, 8, 9, 10, 11].map { changes.moved($0, after: true) }
        #expect(after == [0, 4, 5, 6, 7, 7, 9, 9, 11, 12])
        #expect(String(decoding: changes.applied(to: Array("0123456789!".utf16)), as: UTF16.self) == "01ab23x67yz!")
        #expect(changes.applied(to: Array(0..<11), new: -1) == [0, 1, -1, -1, 2, 3, -1, 6, 7, -1, -1, 10])
    }

    @Test("swaps in one direction say the same as one after the other")
    func swaps() throws {
        let source = Array("the quick brown fox".utf16)
        let changes = NCodeChanges([
            NCodeChange(0..<3, "a"), NCodeChange(at: 4, "very "), NCodeChange(10..<15, "red"),
        ])
        let swaps = changes.swaps { String(decoding: source[$0], as: UTF16.self) }
        #expect(swaps.map(\.place) == [10, 4, 0])
        #expect(NCodeChanges(swaps: swaps) == changes)
        let back = swaps.reversed().map(\.reversed)
        let undo = try #require(NCodeChanges(swaps: back))
        #expect(undo.applied(to: changes.applied(to: source)) == source)
        for place in 0...source.count {
            #expect(changes.moved(place) == NCodeSwap.moved(place, by: swaps))
        }
        for place in 0...changes.applied(to: source).count {
            #expect(undo.moved(place) == NCodeSwap.moved(place, by: back))
        }
        let mixed = [
            NCodeSwap(place: 5, old: "", new: "a"), NCodeSwap(place: 2, old: "", new: "b"),
            NCodeSwap(place: 9, old: "", new: "c"),
        ]
        #expect(NCodeChanges(swaps: mixed) == nil)
    }
}
