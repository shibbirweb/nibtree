/// Units of a text that give way to others.
package struct NCodeChange: Hashable, Sendable {
    package let range: Range<Int>
    package let text: String

    package init(_ range: Range<Int>, _ text: String) {
        self.range = range
        self.text = text
    }

    package init(at place: Int, _ text: String) {
        self.init(place..<place, text)
    }

    var isNothing: Bool { range.isEmpty && text.isEmpty }
}

/// Changes of one text that are made together: in its order, none over another, all places as before any of them.
package struct NCodeChanges: Equatable, Sendable {
    package let all: [NCodeChange]
    /// How far what is after a change moved, by that one and the ones before it.
    private let shifts: [Int]

    /// `changes` must be in the order of the text already.
    package init(_ changes: [NCodeChange]) {
        all = changes.filter { !$0.isNothing }
        var shift = 0
        shifts = all.map { change in
            shift += change.text.utf16.count - change.range.count
            return shift
        }
    }

    /// Swaps that go through the text in one direction, as all do that an editor makes at several carets; nil for
    /// others, whose places say nothing without the ones before.
    package init?(swaps: [NCodeSwap]) {
        guard swaps.count > 1 else {
            self.init(swaps.map { NCodeChange($0.place..<$0.place + $0.old.utf16.count, $0.new) })
            return
        }
        let olds = swaps.map { $0.old.utf16.count }
        if swaps.indices.dropFirst().allSatisfy({ swaps[$0].place + olds[$0] <= swaps[$0 - 1].place }) {
            self.init(
                swaps.indices.reversed().map { index in
                    NCodeChange(swaps[index].place..<swaps[index].place + olds[index], swaps[index].new)
                })
            return
        }
        var (changes, shift, end): ([NCodeChange], Int, Int) = ([], 0, 0)
        for (swap, old) in zip(swaps, olds) {
            guard swap.place >= end else {
                return nil
            }
            changes.append(NCodeChange(swap.place - shift..<swap.place - shift + old, swap.new))
            let new = swap.new.utf16.count
            shift += new - old
            end = swap.place + new
        }
        self.init(changes)
    }

    package var isEmpty: Bool { all.isEmpty }

    /// As swaps from the last to the first, so that no place moves. `old` gives the units of a range.
    package func swaps(_ old: (Range<Int>) -> String) -> [NCodeSwap] {
        all.reversed().map { NCodeSwap(place: $0.range.lowerBound, old: old($0.range), new: $0.text) }
    }

    /// Where a place is after them, CodeMirror's `mapPos`: in what went away it is at its start, or with `after` at its
    /// end; where something was put in it stays before that, or goes behind it.
    package func moved(_ place: Int, after: Bool = false) -> Int {
        var (low, high) = (0, all.count)
        while low < high {
            let middle = (low + high) / 2
            let range = all[middle].range
            if range.upperBound < place || (range.upperBound == place && (after || !range.isEmpty)) {
                low = middle + 1
            } else {
                high = middle
            }
        }
        let shift = low > 0 ? shifts[low - 1] : 0
        guard low < all.count, all[low].range.lowerBound < place else {
            return place + shift
        }
        let start = all[low].range.lowerBound + shift
        return after ? start + all[low].text.utf16.count : start
    }

    /// The text after them.
    package func applied(to source: [UInt16]) -> [UInt16] {
        var (units, spot): ([UInt16], Int) = ([], 0)
        units.reserveCapacity(source.count + max(0, shifts.last ?? 0))
        for change in all {
            units += source[spot..<change.range.lowerBound]
            units += change.text.utf16
            spot = change.range.upperBound
        }
        return units + source[spot...]
    }

    /// A value for each unit, kept for the ones that stay. New units have `new`.
    package func applied<Value>(to values: [Value], new: Value) -> [Value] {
        var (next, spot): ([Value], Int) = ([], 0)
        next.reserveCapacity(values.count + max(0, shifts.last ?? 0))
        for change in all {
            next += values[spot..<change.range.lowerBound]
            next += repeatElement(new, count: change.text.utf16.count)
            spot = change.range.upperBound
        }
        return next + values[spot...]
    }
}

/// What a command does: its changes, and the carets after them.
package struct NCodeEdit: Equatable, Sendable {
    package let changes: NCodeChanges
    package let carets: NCodeCarets

    package init(_ changes: NCodeChanges, _ carets: NCodeCarets) {
        self.changes = changes
        self.carets = carets
    }
}
