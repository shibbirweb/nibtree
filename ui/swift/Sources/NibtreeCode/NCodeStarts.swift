/// Where the lines of a text start.
package enum NCodeStarts {
    /// All of them in a text.
    package static func all(in units: [UInt16]) -> [Int] {
        [0] + units.indices.lazy.filter { units[$0] == .newline }.map { $0 + 1 }
    }

    /// The starts after the units in `old` gave way to `units`. Only what changed is looked at, so a key costs the same
    /// in a long text as in a short one but for the numbers after it.
    package static func edited(_ starts: [Int], replacing old: Range<Int>, with units: [UInt16]) -> [Int] {
        // A line starts after its newline, so the ones that go are after the first of these units.
        let first = firstIndex(in: starts, above: old.lowerBound)
        let last = firstIndex(in: starts, above: old.upperBound)
        let shift = units.count - old.count
        var next = Array(starts[..<first])
        next.reserveCapacity(starts.count)
        for (index, unit) in units.enumerated() where unit == .newline {
            next.append(old.lowerBound + index + 1)
        }
        for start in starts[last...] {
            next.append(start + shift)
        }
        return next
    }

    private static func firstIndex(in starts: [Int], above place: Int) -> Int {
        var (low, high) = (0, starts.count)
        while low < high {
            let middle = (low + high) / 2
            if starts[middle] <= place {
                low = middle + 1
            } else {
                high = middle
            }
        }
        return low
    }
}
