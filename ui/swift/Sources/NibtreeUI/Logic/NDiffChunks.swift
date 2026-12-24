/// One text of a diff: its UTF-16 units with "\n" at the end of every line, and where its lines start.
struct NDiffText: Equatable, Sendable {
    let units: [UInt16]
    /// Where each line starts. An empty text has one line, and a last newline starts one, as in CodeMirror.
    let starts: [Int]

    init(_ value: String) {
        self.init(units: Array(NCodeLines.normalized(value).utf16))
    }

    init(units: [UInt16]) {
        self.units = units
        starts = [0] + units.indices.filter { units[$0] == .newline }.map { $0 + 1 }
    }

    /// The start of a line; for the line after the last one, a unit past the end, where a chunk can end too.
    func start(_ line: Int) -> Int { line < starts.count ? starts[line] : units.count + 1 }

    /// A line's units without its newline.
    func range(_ line: Int) -> Range<Int> { starts[line]..<(start(line + 1) - 1) }

    /// The line that `index` is in. A newline is in the line it ends.
    func line(at index: Int) -> Int {
        var (low, high) = (0, starts.count - 1)
        while low < high {
            let middle = (low + high + 1) / 2
            if starts[middle] <= index {
                low = middle
            } else {
                high = middle - 1
            }
        }
        return low
    }

    func string(_ range: Range<Int>) -> String { String(decoding: units[range], as: UTF16.self) }

    /// Where each unit of a line is, and its end, once its tabs are drawn as spaces; nil for a line without tabs.
    func columns(_ line: Int) -> [Int]? {
        let range = range(line)
        guard units[range].contains(9) else {
            return nil
        }
        var columns = [0]
        var (column, shown) = (0, 0)
        for character in string(range) {
            if character == "\t" {
                let count = NCodePage.tabSize - column % NCodePage.tabSize
                column += count
                shown += count
                columns.append(shown)
            } else {
                column += 1
                for _ in character.utf16 {
                    shown += 1
                    columns.append(shown)
                }
            }
        }
        return columns
    }
}

/// Changed lines next to each other: CodeMirror's `Chunk`. A side is empty when its `to` is its `from`, or goes from
/// the start of its first line to a unit past the end of its last one.
struct NDiffChunk: Equatable, Sendable {
    /// The changes in it, counted from the chunk's start on each side.
    let changes: [NDiffChange]
    let fromA, toA, fromB, toB: Int

    var kind: NChunkKind {
        if fromA == toA {
            return .added
        }
        return fromB == toB ? .deleted : .modified
    }

    func linesA(_ text: NDiffText) -> Range<Int> { Self.lines(fromA, toA, in: text) }

    func linesB(_ text: NDiffText) -> Range<Int> { Self.lines(fromB, toB, in: text) }

    /// The lines of one side; an empty side is at the line that comes after it.
    private static func lines(_ from: Int, _ to: Int, in text: NDiffText) -> Range<Int> {
        let first = text.line(at: from)
        return to > from ? first..<(text.line(at: to - 1) + 1) : first..<first
    }

    static func all(from a: NDiffText, to b: NDiffText) -> [NDiffChunk] {
        let changes = NTextDiff.changes(from: a.units, to: b.units)
        var chunks: [NDiffChunk] = []
        var index = 0
        while index < changes.count {
            let (fromA, fromB) = start(changes[index], a, b)
            var (toA, toB) = end(changes[index], a, b)
            var inside = [changes[index].moved(-fromA, -fromB)]
            index += 1
            while index < changes.count {
                let next = start(changes[index], a, b)
                if next.0 > toA + 1 && next.1 > toB + 1 {
                    break
                }
                inside.append(changes[index].moved(-fromA, -fromB))
                (toA, toB) = end(changes[index], a, b)
                index += 1
            }
            chunks.append(
                NDiffChunk(changes: inside, fromA: fromA, toA: max(fromA, toA), fromB: fromB, toB: max(fromB, toB)))
        }
        return chunks
    }

    /// The start of the lines a change is in. One that starts at the end of a line on both sides is in the next ones.
    private static func start(_ change: NDiffChange, _ a: NDiffText, _ b: NDiffText) -> (Int, Int) {
        let (lineA, lineB) = (a.line(at: change.fromA), b.line(at: change.fromB))
        let isAtEnd = a.range(lineA).upperBound == change.fromA && b.range(lineB).upperBound == change.fromB
        if isAtEnd && change.fromA < a.units.count && change.fromB < b.units.count {
            return (change.fromA + 1, change.fromB + 1)
        }
        return (a.starts[lineA], b.starts[lineB])
    }

    private static func end(_ change: NDiffChange, _ a: NDiffText, _ b: NDiffText) -> (Int, Int) {
        let (lineA, lineB) = (a.line(at: change.toA), b.line(at: change.toB))
        if a.starts[lineA] == change.toA && b.starts[lineB] == change.toB {
            return (change.toA, change.toB)
        }
        return (a.start(lineA + 1), b.start(lineB + 1))
    }
}
