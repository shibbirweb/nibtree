/// Which lines of a text share a row. A fold puts the line it ends in behind the one it begins in: `if a {…}`. Lines
/// and rows count from 0. Rows are those of a view that does not wrap.
package struct NCodeRows: Equatable, Sendable {
    /// Lines in one row.
    private struct Joined: Equatable {
        let first: Int
        var last: Int
        /// How many lines above it have no row of their own.
        let gone: Int

        var row: Int { first - gone }
    }

    package let lineCount: Int
    private var joined: [Joined] = []

    /// Each line has its row.
    package init(lineCount: Int) {
        self.lineCount = lineCount
    }

    package init(_ folds: NCodeFolds, starts: [Int]) {
        lineCount = starts.count
        var (gone, line) = (0, 0)
        for fold in folds.hidden {
            let first = Self.line(at: fold.lowerBound, starts, from: line)
            let last = Self.line(at: fold.upperBound, starts, from: first)
            line = last
            guard first < last else {
                continue
            }
            if let before = joined.last, before.last == first {
                joined[joined.count - 1].last = last
            } else {
                joined.append(Joined(first: first, last: last, gone: gone))
            }
            gone += last - first
        }
    }

    private static func line(at place: Int, _ starts: [Int], from first: Int) -> Int {
        var (low, high) = (first, starts.count - 1)
        while low < high {
            let middle = (low + high + 1) / 2
            if starts[middle] <= place {
                low = middle
            } else {
                high = middle - 1
            }
        }
        return low
    }

    /// The last one that `isBefore` says yes to; they are in order.
    private func last(where isBefore: (Joined) -> Bool) -> Joined? {
        var (low, high) = (0, joined.count)
        while low < high {
            let middle = (low + high) / 2
            if isBefore(joined[middle]) {
                low = middle + 1
            } else {
                high = middle
            }
        }
        return low > 0 ? joined[low - 1] : nil
    }

    package var count: Int { lineCount - (joined.last.map { $0.gone + $0.last - $0.first } ?? 0) }

    package func row(ofLine line: Int) -> Int {
        guard let above = last(where: { $0.first <= line }) else {
            return line
        }
        return line <= above.last ? above.row : line - above.gone - (above.last - above.first)
    }

    /// The lines of a row, mostly one.
    package func lines(ofRow row: Int) -> ClosedRange<Int> {
        guard let above = last(where: { $0.row <= row }) else {
            return row...row
        }
        if above.row == row {
            return above.first...above.last
        }
        let line = row + above.gone + (above.last - above.first)
        return line...line
    }

    /// It begins behind another one, so it has no number.
    package func isJoined(_ line: Int) -> Bool { lines(ofRow: row(ofLine: line)).lowerBound != line }
}
