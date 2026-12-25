/// A terminal's new size. Full lines wrap anew, as in xterm, but for the one with the cursor, which the shell draws
/// again itself.
extension NTerminalGrid {
    mutating func resize(columns next: Int, rows count: Int) {
        change(rows: count)
        if next != columns {
            if scrollback > 0 {
                reflow(to: next)
            } else {
                lines = lines.map { $0.resized(to: next) }
                columns = next
            }
        }
        if base > scrollback {
            drop(base - scrollback)
        }
        x = min(x, columns - 1)
        y = min(max(y, 0), rows - 1)
        top = 0
        bottom = rows - 1
    }

    /// More rows show lines from above the screen, unless there is something under the cursor. Fewer take the lines
    /// under the cursor away first.
    private mutating func change(rows count: Int) {
        while rows < count {
            if base > 0, base + y + 1 >= lines.count {
                base -= 1
                y += 1
            } else {
                lines.append(NTerminalLine(columns: columns))
            }
            rows += 1
        }
        while rows > count {
            if lines.count > base + y + 1 {
                lines.removeLast()
            } else {
                base += 1
                y -= 1
            }
            rows -= 1
        }
    }

    private mutating func reflow(to next: Int) {
        let cursor = base + y
        var moved = cursor
        var result: [NTerminalLine] = []
        var start = 0
        while start < lines.count {
            var end = start + 1
            while end < lines.count, lines[end].continues {
                end += 1
            }
            let group = Array(lines[start..<end])
            if (start..<end).contains(cursor) {
                moved = result.count + cursor - start
                result.append(contentsOf: group.map { $0.resized(to: next) })
            } else {
                result.append(contentsOf: Self.wrap(group, to: next))
            }
            start = end
        }
        lines = result
        columns = next
        settle(cursor: moved)
    }

    /// Puts the screen around the cursor's line: at the same row if lines had scrolled away, else as high as it fits.
    private mutating func settle(cursor: Int) {
        var first = max(0, base == 0 ? cursor - rows + 1 : cursor - y)
        while lines.count > first + rows, lines.count - 1 > cursor, lines[lines.count - 1].drawnLength == 0 {
            lines.removeLast()
        }
        if lines.count > first + rows {
            first = min(cursor, lines.count - rows)
            lines.removeLast(lines.count - first - rows)
        }
        while lines.count < first + rows {
            lines.append(NTerminalLine(columns: columns))
        }
        base = first
        y = cursor - first
    }

    /// Lines that go on from each other, at another width.
    private static func wrap(_ group: [NTerminalLine], to columns: Int) -> [NTerminalLine] {
        if group.count == 1, group[0].length <= columns {
            return [group[0].resized(to: columns)]
        }
        var cells: [NTerminalCell] = []
        for (index, line) in group.enumerated() {
            guard index + 1 < group.count else {
                cells.append(contentsOf: line.cells.prefix(line.length))
                break
            }
            // A wide character that did not fit left the last cell empty.
            let isShort = line.cells.last?.code == 0 && line.cells.last?.width == 1
            let gap = isShort && group[index + 1].cells.first?.width == 2 ? 1 : 0
            cells.append(contentsOf: line.cells.dropLast(gap))
        }
        var wrapped: [NTerminalLine] = []
        var start = 0
        repeat {
            var end = min(start + columns, cells.count)
            if end < cells.count, cells[end].width == 0 {
                end -= 1
            }
            var line = NTerminalLine(cells: Array(cells[start..<end])).resized(to: columns)
            line.continues = start > 0 || group[0].continues
            wrapped.append(line)
            start = end
        } while start < cells.count
        return wrapped
    }
}
