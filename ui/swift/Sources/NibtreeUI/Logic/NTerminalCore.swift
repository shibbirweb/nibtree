/// A terminal without its view: what a program wrote becomes lines of cells, as xterm.js does it. Pictures, links and
/// changes to the palette are left out.
struct NTerminalCore: Sendable {
    enum CursorShape: Sendable {
        case block, underline, bar
    }

    /// What the program hears of the pointer.
    enum Mouse: Sendable {
        case none, presses, clicks, drags, moves
    }

    struct Modes: Sendable {
        var applicationCursor = false
        var wraps = true
        var inserts = false
        /// Rows count from the start of the scrolling rows.
        var origin = false
        var newLine = false
        var bracketedPaste = false
        var focus = false
        var mouse = Mouse.none
        var mouseIsText = false
        var showsCursor = true
        /// xterm draws no cursor before the terminal had the keyboard or the program showed or hid it.
        var cursorIsReady = false
        var cursor = CursorShape.block
    }

    private struct Saved: Sendable {
        var x = 0
        var y = 0
        var style = NTerminalStyle()
        var origin = false
        var drawings = [false, false]
        var charset = 0
    }

    static let columns = 80
    static let rows = 24
    static let tab = 8

    private let scrollback: Int
    /// The screen on show, and the other one of the main and the full-screen programs' screens.
    var grid: NTerminalGrid
    private var other: NTerminalGrid
    private(set) var isAlternate = false
    var modes = Modes()
    var style = NTerminalStyle()
    var clusters = NTerminalClusters()
    var tabs: Set<Int> = []
    /// Whether G0 and G1 are the line drawing set, and which of them is in use.
    var drawings = [false, false]
    var charset = 0
    private var saved = [Saved(), Saved()]
    private var parser = NTerminalParser()

    /// For the view, which empties them: answers to the program, bells, a new title and the colors asked for.
    var replies = ""
    var bells = 0
    var title: String?
    var asked: [Int] = []

    init(columns: Int = Self.columns, rows: Int = Self.rows, scrollback: Int) {
        self.scrollback = scrollback
        grid = NTerminalGrid(columns: columns, rows: rows, scrollback: scrollback)
        other = NTerminalGrid(columns: columns, rows: rows, scrollback: 0)
        resetTabs(from: 0)
    }

    mutating func feed(_ bytes: some Sequence<UInt8>) {
        for byte in bytes {
            guard let action = parser.next(byte) else {
                continue
            }
            switch action {
            case .print(let code): print(code)
            case .control(let byte): control(byte)
            case .escape(let marks, let final): escape(marks, final)
            case .sequence(let sequence): run(sequence)
            case .system(let command): system(command)
            }
        }
    }

    mutating func resize(columns: Int, rows: Int) {
        let old = grid.columns
        grid.resize(columns: columns, rows: rows)
        other.resize(columns: columns, rows: rows)
        if columns > old {
            resetTabs(from: old)
        }
    }

    /// Everything as at the start, but for the size.
    mutating func reset() {
        self = NTerminalCore(columns: grid.columns, rows: grid.rows, scrollback: scrollback)
    }

    /// Drops the lines above the cursor's, which becomes the first.
    mutating func clear() {
        let cursor = grid.base + grid.y
        if cursor > 0 {
            for _ in 0..<grid.y {
                grid.lines.append(NTerminalLine(columns: grid.columns))
            }
            grid.base = cursor
            grid.drop(cursor)
        }
        grid.y = 0
        grid.eraseRows(1..<grid.rows, paper: .standard)
    }

    /// The tab stops of columns that are new.
    private mutating func resetTabs(from column: Int) {
        for stop in stride(from: 0, to: grid.columns, by: Self.tab) where stop >= column {
            tabs.insert(stop)
        }
    }

    // MARK: Screens

    /// A full-screen program's screen starts empty, with the cursor where it was.
    mutating func showAlternate(_ shows: Bool) {
        guard shows != isAlternate else {
            return
        }
        isAlternate = shows
        swap(&grid, &other)
        if shows {
            grid.eraseRows(0..<grid.rows, paper: style.paper)
            grid.x = other.x
            grid.y = other.y
            grid.top = 0
            grid.bottom = grid.rows - 1
        }
    }

    mutating func saveCursor() {
        saved[isAlternate ? 1 : 0] = Saved(
            x: grid.x, y: grid.y, style: style, origin: modes.origin, drawings: drawings, charset: charset)
    }

    mutating func restoreCursor() {
        let last = saved[isAlternate ? 1 : 0]
        grid.x = min(last.x, grid.columns - 1)
        grid.y = min(last.y, grid.rows - 1)
        style = last.style
        modes.origin = last.origin
        drawings = last.drawings
        charset = last.charset
    }

    // MARK: Characters

    private static let drawn: [UInt32] = [
        0x25C6, 0x2592, 0x2409, 0x240C, 0x240D, 0x240A, 0xB0, 0xB1, 0x2424, 0x240B, 0x2518, 0x2510, 0x250C, 0x2514,
        0x253C, 0x23BA, 0x23BB, 0x2500, 0x23BC, 0x23BD, 0x251C, 0x2524, 0x2534, 0x252C, 0x2502, 0x2264, 0x2265,
        0x3C0, 0x2260, 0xA3, 0xB7,
    ]
    private static let firstDrawn: UInt32 = 0x60

    private mutating func print(_ typed: UInt32) {
        var code = typed
        if drawings[charset], (Self.firstDrawn...0x7E).contains(typed) {
            code = Self.drawn[Int(typed - Self.firstDrawn)]
        }
        let width = NTerminalWidth.of(code)
        if width > 0 {
            grid.put(code, width: width, style: style, wraps: modes.wraps, inserts: modes.inserts)
        } else if let column = grid.joined {
            let line = grid.base + grid.y
            grid.lines[line].cells[column].code = clusters.adding(code, to: grid.lines[line].cells[column].code)
        }
    }

    private mutating func control(_ byte: UInt8) {
        switch byte {
        case 0x07:
            bells += 1
        case 0x08:
            grid.x = max(0, min(grid.x, grid.columns - 1) - 1)
        case 0x09:
            tab(by: 1)
        case 0x0A, 0x0B, 0x0C:
            if modes.newLine {
                grid.x = 0
            }
            grid.x = min(grid.x, grid.columns - 1)
            grid.down(paper: style.paper)
        case 0x0D:
            grid.x = 0
        case 0x0E:
            charset = 1
        case 0x0F:
            charset = 0
        default:
            break
        }
    }

    mutating func tab(by count: Int) {
        for _ in 0..<min(count, grid.columns) {
            grid.x = min(tabs.filter { $0 > grid.x }.min() ?? grid.columns - 1, grid.columns - 1)
        }
    }

    mutating func tabBack(by count: Int) {
        for _ in 0..<min(count, grid.columns) {
            grid.x = tabs.filter { $0 < grid.x }.max() ?? 0
        }
    }

    // MARK: Reading

    /// A line's text. A line that goes on below keeps the spaces at its end.
    func words(_ index: Int, columns: Range<Int>? = nil) -> String {
        let line = grid.lines[index]
        let goesOn = index + 1 < grid.lines.count && grid.lines[index + 1].continues
        let end = min(columns?.upperBound ?? line.cells.count, goesOn ? line.cells.count : line.length)
        let start = min(columns?.lowerBound ?? 0, end)
        return line.cells[start..<end].filter { $0.width > 0 }.map { clusters.text($0.code) }.joined()
    }

    /// All lines up to the last with something on it.
    var text: String {
        let last = grid.lines.lastIndex { $0.length > 0 } ?? -1
        var all = ""
        for index in 0..<(last + 1) {
            if index > 0, !grid.lines[index].continues {
                all += "\n"
            }
            all += words(index)
        }
        return all
    }
}
