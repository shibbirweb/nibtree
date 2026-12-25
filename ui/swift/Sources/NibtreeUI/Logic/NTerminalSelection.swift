/// A place between two cells. Its line's number counts the lines that were dropped too, so it stays on its text.
struct NTerminalSpot: Comparable, Sendable {
    var line: Int
    var column: Int

    static func < (left: NTerminalSpot, right: NTerminalSpot) -> Bool {
        (left.line, left.column) < (right.line, right.column)
    }
}

struct NTerminalSelection: Equatable, Sendable {
    var anchor: NTerminalSpot
    var head: NTerminalSpot

    var low: NTerminalSpot { min(anchor, head) }
    var high: NTerminalSpot { max(anchor, head) }
    var isEmpty: Bool { anchor == head }

    /// The selected columns of a line, or nil for none.
    func columns(of line: Int, count: Int) -> Range<Int>? {
        guard !isEmpty, (low.line...high.line).contains(line) else {
            return nil
        }
        let start = line == low.line ? min(low.column, count) : 0
        let end = line == high.line ? min(high.column, count) : count
        return start < end ? start..<end : nil
    }

    /// This selection drawn out to hold `other` whole, as when words are dragged over.
    func joined(_ other: NTerminalSelection) -> NTerminalSelection {
        other.low < low
            ? NTerminalSelection(anchor: high, head: other.low)
            : NTerminalSelection(anchor: low, head: max(high, other.high))
    }
}

extension NTerminalCore {
    /// xterm's `wordSeparator`.
    private static let separators: Set<String> = [" ", "(", ")", "[", "]", "{", "}", "'", ",", "\"", "`"]

    private func index(_ line: Int) -> Int? {
        let index = line - grid.dropped
        return grid.lines.indices.contains(index) ? index : nil
    }

    /// The word at a cell, or the run of separators.
    func word(at spot: NTerminalSpot) -> NTerminalSelection {
        guard let index = index(spot.line) else {
            return NTerminalSelection(anchor: spot, head: spot)
        }
        let cells = grid.lines[index].cells
        let isSeparator = { (column: Int) in
            cells[column].width > 0 && Self.separators.contains(clusters.text(cells[column].code))
        }
        let middle = min(max(spot.column, 0), cells.count - 1)
        let kind = isSeparator(middle)
        var (start, end) = (middle, middle + 1)
        while start > 0, isSeparator(start - 1) == kind {
            start -= 1
        }
        while end < cells.count, isSeparator(end) == kind {
            end += 1
        }
        return NTerminalSelection(
            anchor: NTerminalSpot(line: spot.line, column: start), head: NTerminalSpot(line: spot.line, column: end))
    }

    /// A line whole, with the lines it was wrapped over.
    func wholeLine(at spot: NTerminalSpot) -> NTerminalSelection {
        guard let index = index(spot.line) else {
            return NTerminalSelection(anchor: spot, head: spot)
        }
        var (start, end) = (index, index)
        while start > 0, grid.lines[start].continues {
            start -= 1
        }
        while end + 1 < grid.lines.count, grid.lines[end + 1].continues {
            end += 1
        }
        return NTerminalSelection(
            anchor: NTerminalSpot(line: start + grid.dropped, column: 0),
            head: NTerminalSpot(line: end + grid.dropped, column: grid.columns))
    }

    func words(of selection: NTerminalSelection) -> String {
        var text = ""
        let first = max(selection.low.line, grid.dropped)
        let last = min(selection.high.line, grid.dropped + grid.lines.count - 1)
        guard !selection.isEmpty, first <= last else {
            return ""
        }
        for line in first...last {
            let index = line - grid.dropped
            if line > first, !grid.lines[index].continues {
                text += "\n"
            }
            if let columns = selection.columns(of: line, count: grid.columns) {
                text += words(index, columns: columns)
            }
        }
        return text
    }
}
