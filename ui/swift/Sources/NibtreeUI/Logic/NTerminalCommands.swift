/// The commands a program sends between its text: xterm.js's `InputHandler`.
extension NTerminalCore {
    private static func byte(_ letter: Unicode.Scalar) -> UInt8 { UInt8(ascii: letter) }

    // MARK: Escapes

    mutating func escape(_ marks: [UInt8], _ final: UInt8) {
        if let mark = marks.first {
            escape(mark: mark, final)
            return
        }
        switch Unicode.Scalar(final) {
        case "7": saveCursor()
        case "8": restoreCursor()
        case "D": grid.down(paper: style.paper)
        case "E":
            grid.x = 0
            grid.down(paper: style.paper)
        case "H": tabs.insert(min(grid.x, grid.columns - 1))
        case "M": grid.up(paper: style.paper)
        case "c": reset()
        default: break
        }
    }

    private mutating func escape(mark: UInt8, _ final: UInt8) {
        switch Unicode.Scalar(mark) {
        case "(": drawings[0] = final == Self.byte("0")
        case ")": drawings[1] = final == Self.byte("0")
        case "#" where final == Self.byte("8"):
            // The screen alignment test.
            for row in 0..<grid.rows {
                for column in 0..<grid.columns {
                    grid.lines[grid.base + row].cells[column] = NTerminalCell(code: UInt32(Self.byte("E")))
                }
            }
            grid.x = 0
            grid.y = 0
        default: break
        }
    }

    // MARK: Sequences

    mutating func run(_ sequence: NTerminalSequence) {
        guard sequence.marks.isEmpty else {
            runMarked(sequence)
            return
        }
        switch sequence.prefix {
        case 0: runPlain(sequence)
        case Self.byte("?"): runPrivate(sequence)
        case Self.byte(">") where sequence.final == Self.byte("c"): replies += "\u{1B}[>0;276;0c"
        default: break
        }
    }

    private mutating func runMarked(_ sequence: NTerminalSequence) {
        switch (sequence.marks[0], sequence.final) {
        case (Self.byte(" "), Self.byte("q")):
            switch sequence.number(0) {
            case 3, 4: modes.cursor = .underline
            case 5, 6: modes.cursor = .bar
            default: modes.cursor = .block
            }
        case (Self.byte("!"), Self.byte("p")):
            let mouse = modes.mouse
            modes = Modes()
            modes.mouse = mouse
            modes.cursorIsReady = true
            style = NTerminalStyle()
            drawings = [false, false]
            charset = 0
            grid.top = 0
            grid.bottom = grid.rows - 1
        default: break
        }
    }

    private mutating func runPlain(_ sequence: NTerminalSequence) {
        let count = sequence.number(0)
        let paper = style.paper
        switch Unicode.Scalar(sequence.final) {
        case "@": grid.insertCells(count, paper: paper)
        case "A": move(up: count)
        case "B", "e": move(down: count)
        case "C", "a": move(toColumn: column + count)
        case "D": move(toColumn: column - count)
        case "E":
            move(down: count)
            grid.x = 0
        case "F":
            move(up: count)
            grid.x = 0
        case "G", "`": move(toColumn: count - 1)
        case "H", "f": move(toColumn: sequence.number(1) - 1, row: count - 1)
        case "I": tab(by: count)
        case "J": eraseScreen(sequence.number(0, or: 0))
        case "K": eraseLine(sequence.number(0, or: 0))
        case "L", "M":
            if (grid.top...grid.bottom).contains(grid.y) {
                let isDelete = sequence.final == Self.byte("M")
                grid.shift(from: grid.y, by: count, up: isDelete, paper: paper)
                grid.x = 0
            }
        case "P": grid.deleteCells(count, paper: paper)
        case "S": grid.shift(from: grid.top, by: count, up: true, paper: paper)
        case "T" where sequence.params.count < 2: grid.shift(from: grid.top, by: count, up: false, paper: paper)
        case "X": grid.erase(row: grid.y, column..<column + count, paper: paper)
        case "Z": tabBack(by: count)
        case "c": replies += "\u{1B}[?1;2c"
        case "d": move(toColumn: column, row: count - 1)
        case "g": clearTabs(sequence.number(0, or: 0))
        case "h": setModes(sequence, on: true)
        case "l": setModes(sequence, on: false)
        case "m": restyle(sequence.params)
        case "n": report(sequence.number(0, or: 0), mark: "")
        case "r": setScrollingRows(count, sequence.number(1, or: grid.rows))
        case "s": saveCursor()
        case "u": restoreCursor()
        default: break
        }
    }

    private mutating func runPrivate(_ sequence: NTerminalSequence) {
        switch Unicode.Scalar(sequence.final) {
        case "h": setPrivateModes(sequence, on: true)
        case "l": setPrivateModes(sequence, on: false)
        case "J": eraseScreen(sequence.number(0, or: 0))
        case "K": eraseLine(sequence.number(0, or: 0))
        case "n" where sequence.number(0, or: 0) == 6: report(6, mark: "?")
        default: break
        }
    }

    // MARK: The cursor

    /// The cursor's column, back on the screen when the next character wraps.
    private var column: Int { min(grid.x, grid.columns - 1) }

    private mutating func move(toColumn column: Int) {
        grid.x = min(max(column, 0), grid.columns - 1)
    }

    private mutating func move(toColumn column: Int, row: Int) {
        move(toColumn: column)
        let first = modes.origin ? grid.top : 0
        let last = modes.origin ? grid.bottom : grid.rows - 1
        grid.y = min(max(row + first, first), last)
    }

    /// Up and down stop at the end of the scrolling rows, when the cursor starts among them.
    private mutating func move(up count: Int) {
        grid.y = max(grid.y - count, grid.y >= grid.top ? grid.top : 0)
        move(toColumn: grid.x)
    }

    private mutating func move(down count: Int) {
        grid.y = min(grid.y + count, grid.y <= grid.bottom ? grid.bottom : grid.rows - 1)
        move(toColumn: grid.x)
    }

    private mutating func setScrollingRows(_ first: Int, _ last: Int) {
        let last = min(last, grid.rows)
        guard first < last else {
            return
        }
        grid.top = first - 1
        grid.bottom = last - 1
        move(toColumn: 0, row: 0)
    }

    private mutating func clearTabs(_ kind: Int) {
        if kind == 0 {
            tabs.remove(grid.x)
        } else if kind == 3 {
            tabs.removeAll()
        }
    }

    private mutating func report(_ kind: Int, mark: String) {
        if kind == 5 {
            replies += "\u{1B}[0n"
        } else if kind == 6 {
            replies += "\u{1B}[\(mark)\(grid.y + 1);\(column + 1)R"
        }
    }

    // MARK: Erasing

    private mutating func eraseLine(_ kind: Int) {
        switch kind {
        case 0: grid.erase(row: grid.y, grid.x..<max(grid.x, grid.columns), paper: style.paper)
        case 1: grid.erase(row: grid.y, 0..<column + 1, paper: style.paper)
        case 2: grid.erase(row: grid.y, 0..<grid.columns, paper: style.paper)
        default: break
        }
    }

    private mutating func eraseScreen(_ kind: Int) {
        switch kind {
        case 0:
            eraseLine(0)
            grid.eraseRows(grid.y + 1..<grid.rows, paper: style.paper)
        case 1:
            grid.eraseRows(0..<grid.y, paper: style.paper)
            eraseLine(1)
        case 2: grid.eraseRows(0..<grid.rows, paper: style.paper)
        case 3 where grid.base > 0: grid.drop(grid.base)
        default: break
        }
    }
}
