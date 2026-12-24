/// The lines of one screen, its cursor and, on the main screen, the lines that scrolled away. There are always `rows`
/// lines from `base` on.
struct NTerminalGrid: Sendable {
    /// Lines that scroll away go in batches: dropping one at a time would move all others for each.
    private static let slack = 200

    /// How many lines to keep above the screen; 0 for a full-screen program's.
    let scrollback: Int
    var columns: Int
    var rows: Int
    var lines: [NTerminalLine]
    /// The screen's first line.
    var base = 0
    /// The cursor. `x` is `columns` after the last column was written: the next character wraps.
    var x = 0
    var y = 0
    /// The rows that scroll.
    var top = 0
    var bottom: Int
    /// How many lines were dropped from the start, so a line's number (`dropped` and its index) never changes.
    private(set) var dropped = 0

    init(columns: Int, rows: Int, scrollback: Int) {
        self.columns = columns
        self.rows = rows
        self.scrollback = scrollback
        bottom = rows - 1
        lines = Array(repeating: NTerminalLine(columns: columns), count: rows)
    }

    // MARK: Scrolling

    /// Up by one line. The first line goes above the screen, unless only the rows under it scroll.
    mutating func scroll(paper: NTerminalColor, continues: Bool = false) {
        var line = NTerminalLine(columns: columns, paper: paper)
        line.continues = continues
        guard top == 0 else {
            lines.remove(at: base + top)
            lines.insert(line, at: base + bottom)
            return
        }
        lines.insert(line, at: base + bottom + 1)
        base += 1
        if base > scrollback + (scrollback > 0 ? Self.slack : 0) {
            drop(base - scrollback)
        }
    }

    mutating func drop(_ count: Int) {
        lines.removeFirst(count)
        base -= count
        dropped += count
    }

    /// Takes lines out at `row` and puts blank ones in at the end of the scrolling rows, or the other way around.
    mutating func shift(from row: Int, by count: Int, up: Bool, paper: NTerminalColor) {
        guard row <= bottom else {
            return
        }
        for _ in 0..<min(count, bottom - row + 1) {
            lines.remove(at: base + (up ? row : bottom))
            lines.insert(NTerminalLine(columns: columns, paper: paper), at: base + (up ? bottom : row))
        }
    }

    /// Down a row, scrolling at the end of the scrolling rows.
    mutating func down(paper: NTerminalColor, continues: Bool = false) {
        if y == bottom {
            scroll(paper: paper, continues: continues)
        } else {
            y = min(y + 1, rows - 1)
            lines[base + y].continues = continues
        }
    }

    /// Up a row, scrolling back at the start of the scrolling rows.
    mutating func up(paper: NTerminalColor) {
        if y == top {
            shift(from: top, by: 1, up: false, paper: paper)
        } else {
            y = max(y - 1, 0)
        }
    }

    // MARK: Cells

    /// A wide character with a cell taken away leaves blanks.
    private mutating func split(_ line: Int, at column: Int) {
        guard column > 0, column < columns, lines[line].cells[column].width == 0 else {
            return
        }
        lines[line].cells[column - 1] = .blank(lines[line].cells[column - 1].style.paper)
        lines[line].cells[column] = .blank(lines[line].cells[column].style.paper)
    }

    mutating func erase(row: Int, _ range: Range<Int>, paper: NTerminalColor) {
        let range = range.clamped(to: 0..<columns)
        guard !range.isEmpty else {
            return
        }
        let line = base + row
        split(line, at: range.lowerBound)
        split(line, at: range.upperBound)
        for column in range {
            lines[line].cells[column] = .blank(paper)
        }
        if range.lowerBound == 0 {
            lines[line].continues = false
        }
    }

    mutating func eraseRows(_ range: Range<Int>, paper: NTerminalColor) {
        for row in range {
            lines[base + row] = NTerminalLine(columns: columns, paper: paper)
        }
    }

    mutating func insertCells(_ count: Int, paper: NTerminalColor) {
        guard x < columns else {
            return
        }
        let (line, count) = (base + y, min(count, columns - x))
        split(line, at: x)
        split(line, at: columns - count)
        lines[line].cells.removeLast(count)
        lines[line].cells.insert(contentsOf: repeatElement(NTerminalCell.blank(paper), count: count), at: x)
    }

    mutating func deleteCells(_ count: Int, paper: NTerminalColor) {
        guard x < columns else {
            return
        }
        let (line, count) = (base + y, min(count, columns - x))
        split(line, at: x)
        split(line, at: x + count)
        lines[line].cells.removeSubrange(x..<x + count)
        lines[line].cells.append(contentsOf: repeatElement(NTerminalCell.blank(paper), count: count))
    }

    /// Writes a character of `width` cells, on the next row when it does not fit.
    mutating func put(_ code: UInt32, width: Int, style: NTerminalStyle, wraps: Bool, inserts: Bool) {
        if x + width > columns {
            if wraps {
                x = 0
                down(paper: style.paper, continues: true)
            } else if width == 2 {
                return
            } else {
                x = columns - 1
            }
        }
        if inserts {
            insertCells(width, paper: style.paper)
        }
        let line = base + y
        split(line, at: x)
        split(line, at: x + width)
        lines[line].cells[x] = NTerminalCell(style: style, width: UInt8(width), code: code)
        if width == 2 {
            lines[line].cells[x + 1] = NTerminalCell(style: style, width: 0, code: 0)
        }
        x += width
    }

    /// Where the character left of the cursor is, for a mark that joins it.
    var joined: Int? {
        guard x > 0 else {
            return nil
        }
        let cells = lines[base + y].cells
        let column = cells[x - 1].width == 0 ? x - 2 : x - 1
        return column >= 0 && cells[column].code != 0 ? column : nil
    }
}
