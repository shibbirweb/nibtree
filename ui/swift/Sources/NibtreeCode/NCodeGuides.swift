/// Indent guides: how many each line has, and the lines they are drawn as (`src/lib/editor/indentGuides.ts`).
package enum NCodeGuides {
    /// How far a blank line looks up and down for the code around it.
    private static let farthest = 200

    /// Guides of a line with code: one for each step that its indentation starts.
    package static func levels(columns: Int, step: Int) -> Int {
        step > 0 ? (columns + step - 1) / step : 0
    }

    /// Guides of a blank line, from those of the nearest code above and below; nil where there is none.
    package static func blank(above: Int?, below: Int?) -> Int {
        guard let above, let below else {
            return 0
        }
        return above < below ? above + 1 : above == below ? above : below + 1
    }

    /// The guides of some lines, counted from 0. `columns` is the width of the space that any line starts with, nil for
    /// a blank one, so that lines at the edges can look further.
    package static func levels(
        of lines: Range<Int>, lineCount: Int, step: Int, columns: (_ line: Int) -> Int?
    ) -> [Int] {
        func level(_ line: Int) -> Int? { columns(line).map { levels(columns: $0, step: step) } }
        func nearest(_ start: Int, _ step: Int) -> Int? {
            var line = start
            for _ in 0..<farthest where line >= 0 && line < lineCount {
                if let found = level(line) {
                    return found
                }
                line += step
            }
            return nil
        }
        var found: [Int] = []
        var above = nearest(lines.lowerBound - 1, -1)
        var line = lines.lowerBound
        while line < lines.upperBound {
            if let own = level(line) {
                found.append(own)
                above = own
                line += 1
                continue
            }
            // Blank lines in a row share the code below them, which is looked for once.
            var end = line + 1
            while end < lines.upperBound, level(end) == nil {
                end += 1
            }
            let shared = blank(above: above, below: nearest(end, 1))
            found.append(contentsOf: Array(repeating: shared, count: end - line))
            line = end
        }
        return found
    }

    /// A line on the screen with its guides.
    package struct Block: Sendable {
        let top, height: Double
        let levels: Int
        /// It has several rows. The later ones start at the first column, so only the first has guides.
        let isWrapped: Bool

        package init(top: Double, height: Double, levels: Int, isWrapped: Bool = false) {
            self.top = top
            self.height = height
            self.levels = levels
            self.isWrapped = isWrapped
        }
    }

    /// A guide drawn as one line down a block.
    package struct Run: Equatable, Sendable {
        package let level: Int
        package let top: Double
        package fileprivate(set) var bottom: Double

        package init(level: Int, top: Double, bottom: Double) {
            self.level = level
            self.top = top
            self.bottom = bottom
        }
    }

    package static func runs(_ blocks: [Block], rowHeight: Double) -> [Run] {
        var runs: [Run] = []
        var open: [Run?] = []
        func close(_ level: Int) {
            if let run = open[level] {
                runs.append(run)
                open[level] = nil
            }
        }
        for block in blocks {
            let bottom = block.top + (block.isWrapped ? min(rowHeight, block.height) : block.height)
            while open.count < block.levels {
                open.append(nil)
            }
            for level in open.indices {
                guard level < block.levels else {
                    close(level)
                    continue
                }
                if let run = open[level], abs(run.bottom - block.top) < 0.5 {
                    open[level]?.bottom = bottom
                } else {
                    close(level)
                    open[level] = Run(level: level, top: block.top, bottom: bottom)
                }
                if block.isWrapped {
                    close(level)
                }
            }
        }
        open.indices.forEach(close)
        return runs.sorted { ($0.level, $0.top) < ($1.level, $1.top) }
    }
}

extension NCodeSource {
    /// How wide the space before a line's code is; nil for a blank line.
    package func leadColumns(ofLine line: Int, tabSize: Int) -> Int? {
        let range = range(ofLine: line)
        var (columns, start) = (0, range.lowerBound)
        // Most lines have little of it, and a line may be a whole file.
        while start < range.upperBound {
            let end = min(range.upperBound, start + 80)
            for unit in slice(start..<end) {
                switch unit {
                case 32: columns += 1
                case 9: columns += tabSize - columns % tabSize
                default: return columns
                }
            }
            start = end
        }
        return nil
    }
}

/// The margin line (`src/lib/editor/ruler.ts`).
package enum NCodeRuler {
    /// The left edge of a column, from the start of the text.
    package static func offset(column: Int, advance: Double) -> Double { Double(max(0, column)) * advance }
}

extension NCodeCarets {
    /// The places whose lines are the current ones (`src/lib/editor/activeLine.ts`): none while anything is selected,
    /// so that a selection within one line shows.
    package var activePlaces: [Int] { all.allSatisfy(\.isEmpty) ? all.map(\.head) : [] }
}
