import NibtreeCode
import Testing

/// Folds, and the rows that lines have with them.
@Suite("Folds and rows")
struct CodeRowsTests {
    /// Ten lines of three units: line n starts at 4n.
    private let starts = Array(stride(from: 0, to: 40, by: 4))

    /// Folds from behind the first line to before the end of the last one.
    private func folds(_ lines: ClosedRange<Int>...) -> NCodeFolds {
        NCodeFolds(lines.map { $0.lowerBound * 4 + 3..<$0.upperBound * 4 + 1 })
    }

    private func rows(_ folds: NCodeFolds) -> [ClosedRange<Int>] {
        let rows = NCodeRows(folds, starts: starts)
        return (0..<rows.count).map { rows.lines(ofRow: $0) }
    }

    /// Both ways say the same, for every line.
    private func isSound(_ folds: NCodeFolds) -> Bool {
        let rows = NCodeRows(folds, starts: starts)
        return (0..<10).allSatisfy { line in
            let own = rows.lines(ofRow: rows.row(ofLine: line))
            return own.contains(line) && rows.isJoined(line) == (own.lowerBound != line)
        }
    }

    @Test("without a fold each line is a row")
    func none() {
        #expect(rows(NCodeFolds()) == (0..<10).map { $0...$0 })
        #expect(NCodeRows(NCodeFolds(), starts: starts) == NCodeRows(lineCount: 10))
        #expect(isSound(NCodeFolds()))
    }

    @Test("one fold, also at the first and the last line")
    func one() {
        #expect(rows(folds(2...5)) == [0...0, 1...1, 2...5, 6...6, 7...7, 8...8, 9...9])
        #expect(rows(folds(0...3)).first == 0...3)
        #expect(rows(folds(7...9)).last == 7...9)
        #expect(rows(folds(0...9)) == [0...9])
        for one in [folds(2...5), folds(0...3), folds(7...9), folds(0...9)] {
            #expect(isSound(one))
        }
    }

    @Test("a fold that begins where the one before it ends is in the same row")
    func touching() {
        let both = NCodeFolds([7..<17, 18..<29])
        #expect(both.hidden.count == 2)
        #expect(rows(both) == [0...0, 1...7, 8...8, 9...9])
        #expect(isSound(both))
        #expect(rows(folds(1...2, 3...4)) == [0...0, 1...2, 3...4, 5...5, 6...6, 7...7, 8...8, 9...9])
    }

    @Test("a fold in another one shows again when that opens")
    func nested() {
        var both = folds(1...8, 3...5)
        #expect(both.hidden == folds(1...8).hidden)
        #expect(rows(both) == [0...0, 1...8, 9...9])
        let gone = both.open { $0.lowerBound == 7 }
        #expect(gone == [7..<33])
        #expect(both == folds(3...5))
        #expect(isSound(both))
    }

    @Test("a fold within a line takes no row")
    func short() {
        #expect(NCodeRows(NCodeFolds([5..<7]), starts: starts).count == 10)
    }

    @Test("a place in a fold, at its ends and beside it")
    func places() {
        let one = folds(2...5)
        #expect(one.hiding(11) == nil && one.hiding(21) == nil)
        #expect(one.hiding(12) == 11..<21)
        #expect(one.covering(11) == 11..<21 && one.covering(21) == nil)
        #expect(one.over(14, isForward: true) == 21 && one.over(14, isForward: false) == 11)
        #expect(one.over(30, isForward: true) == 30)
        #expect(one.shown(in: 8..<24) == [8..<11, 21..<24])
        #expect(one.shown(in: 12..<20) == [20..<20])
        #expect(one.shown(in: 0..<7) == [0..<7])
    }

    @Test("a place opens every fold it is in, and no other")
    func opens() {
        var some = folds(1...8, 3...5, 6...7)
        let gone = some.open(at: 17)
        #expect(gone.count == 2)
        #expect(some == folds(6...7))
        let none = some.open(at: 27)
        #expect(none.isEmpty)
    }

    // MARK: Edits

    private func moved(_ swap: NCodeSwap, opens: Bool = true) -> (folds: NCodeFolds, isOther: Bool) {
        var one = folds(2...5)
        let isOther = one.move(by: [swap], opens: opens)
        return (one, isOther)
    }

    @Test("an edit above moves it, one below does not")
    func around() {
        #expect(moved(NCodeSwap(place: 0, old: "a", new: "bcd")).folds.all == [13..<23])
        #expect(moved(NCodeSwap(place: 30, old: "a", new: "")).folds.all == [11..<21])
    }

    @Test("what is typed at an end stays outside")
    func ends() {
        #expect(moved(NCodeSwap(place: 11, old: "", new: "x")).folds.all == [12..<22])
        #expect(moved(NCodeSwap(place: 21, old: "", new: "x")).folds.all == [11..<21])
        #expect(moved(NCodeSwap(place: 10, old: "a", new: "")).folds.all == [10..<20])
        #expect(moved(NCodeSwap(place: 21, old: "a", new: "")).folds.all == [11..<21])
    }

    @Test("an edit in it opens it in the view that made it, and stays hidden in the others")
    func inside() {
        for swap in [
            NCodeSwap(place: 14, old: "", new: "xy"), NCodeSwap(place: 20, old: "a", new: ""),
            NCodeSwap(place: 11, old: "a", new: ""),
        ] {
            let own = moved(swap)
            #expect(own.folds.isEmpty && own.isOther)
        }
        #expect(moved(NCodeSwap(place: 14, old: "", new: "xy"), opens: false).folds.all == [11..<23])
        #expect(moved(NCodeSwap(place: 11, old: "a", new: "bc"), opens: false).folds.all == [11..<22])
        let all = NCodeSwap(place: 5, old: String(repeating: "a", count: 20), new: "b")
        #expect(moved(all, opens: false).folds.isEmpty)
    }

    @Test("many edits at once move many folds")
    func many() {
        var some = folds(1...2, 4...6, 7...8)
        let swaps = [28, 16, 0].map { NCodeSwap(place: $0, old: "", new: "//") }
        let isOther = some.move(by: swaps, opens: true)
        #expect(!isOther)
        #expect(some.all == [9..<11, 23..<29, 37..<39])
    }
}
