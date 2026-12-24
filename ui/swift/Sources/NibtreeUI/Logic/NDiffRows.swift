/// One row of a diff's pane.
struct NDiffRow: Equatable, Sendable {
    enum Kind: Sendable {
        /// A line both texts have, one that changed, an old line shown above the new ones (inline), and room for a
        /// line only the other side has.
        case same, changed, removed, filler
    }

    let kind: Kind
    /// Which of the pane's texts its line is from: 0 is the pane's own, the others are parts of the old text (inline).
    var text = 0
    /// The line in that text, from 0.
    var line = 0
    /// What the change of a changed line is, which gives its number a color.
    var chunk = NChunkKind.modified
    /// The change whose lines, all on the other side, go right above this line.
    var gap: NChunkKind?
    /// The changed words, in units from the line's start.
    var words: [Range<Int>] = []

    /// The line number; a filler and a removed line have none.
    var number: Int? { kind == .same || kind == .changed ? line + 1 : nil }

    static let filler = NDiffRow(kind: .filler)
}

/// The rows of a diff's panes, from its chunks.
enum NDiffRows {
    /// Both sides with as many rows, so that every line both have is at the same height: MergeView's spacers.
    static func sides(_ a: NDiffText, _ b: NDiffText, _ chunks: [NDiffChunk]) -> (a: [NDiffRow], b: [NDiffRow]) {
        var (left, right) = (Pane(text: a), Pane(text: b))
        for chunk in chunks {
            align(&left, &right, chunk.fromA, chunk.fromB)
            left.add(chunk.linesA(a), of: chunk, from: chunk.fromA) { $0.fromA..<$0.toA }
            right.add(chunk.linesB(b), of: chunk, from: chunk.fromB) { $0.fromB..<$0.toB }
        }
        align(&left, &right, a.units.count, b.units.count)
        // The last lines, also the ones that have no characters to line up by.
        left.addSame(to: a.starts.count)
        right.addSame(to: b.starts.count)
        pad(&left, &right)
        return (left.rows, right.rows)
    }

    /// Adds the equal lines before the units `endA` and `endB`, next to each other when there are any.
    private static func align(_ left: inout Pane, _ right: inout Pane, _ endA: Int, _ endB: Int) {
        guard left.text.start(left.next) < endA else {
            return
        }
        pad(&left, &right)
        left.addSame(to: left.text.line(at: endA))
        right.addSame(to: right.text.line(at: endB))
    }

    private static func pad(_ left: inout Pane, _ right: inout Pane) {
        let missing = right.rows.count - left.rows.count
        left.rows += Array(repeating: .filler, count: max(0, missing))
        right.rows += Array(repeating: .filler, count: max(0, -missing))
    }

    /// One column: the new text, with the old lines of each change above it. `removed` holds the units of the old text
    /// that each change shows, which rows refer to as text 1 and up.
    static func inline(
        _ a: NDiffText, _ b: NDiffText, _ chunks: [NDiffChunk]
    ) -> (rows: [NDiffRow], removed: [Range<Int>]) {
        var pane = Pane(text: b)
        var removed: [Range<Int>] = []
        for chunk in chunks {
            let lines = chunk.linesB(b)
            pane.addSame(to: lines.lowerBound)
            if chunk.fromA < chunk.toA {
                removed.append(chunk.fromA..<(chunk.toA - 1))
                let old = chunk.linesA(a)
                let parts = words(old, in: a, of: chunk, from: chunk.fromA) { $0.fromA..<$0.toA }
                for (line, words) in parts.enumerated() {
                    pane.rows.append(NDiffRow(kind: .removed, text: removed.count, line: line, words: words))
                }
            }
            pane.add(lines, of: chunk, from: chunk.fromB) { $0.fromB..<$0.toB }
        }
        pane.addSame(to: b.starts.count)
        return (pane.rows, removed)
    }

    private struct Pane {
        let text: NDiffText
        var rows: [NDiffRow] = []
        /// The first line without a row.
        var next = 0
        private var gap: NChunkKind?

        init(text: NDiffText) {
            self.text = text
        }

        /// The equal lines up to `end`.
        mutating func addSame(to end: Int) {
            while next < end {
                rows.append(NDiffRow(kind: .same, line: next, gap: gap))
                gap = nil
                next += 1
            }
        }

        /// A change's lines, or a mark on the next line when this side has none.
        mutating func add(
            _ lines: Range<Int>, of chunk: NDiffChunk, from start: Int, side: (NDiffChange) -> Range<Int>
        ) {
            if lines.isEmpty {
                gap = chunk.kind
                return
            }
            addSame(to: lines.lowerBound)
            let words = NDiffRows.words(lines, in: text, of: chunk, from: start, side: side)
            for (line, words) in zip(lines, words) {
                rows.append(NDiffRow(kind: .changed, line: line, chunk: chunk.kind, gap: gap, words: words))
                gap = nil
            }
            next = lines.upperBound
        }
    }

    /// The changed units of each of a chunk's lines, from the line's start.
    private static func words(
        _ lines: Range<Int>, in text: NDiffText, of chunk: NDiffChunk, from start: Int,
        side: (NDiffChange) -> Range<Int>
    ) -> [[Range<Int>]] {
        var index = 0
        return lines.map { line in
            let units = text.range(line)
            var words: [Range<Int>] = []
            while index < chunk.changes.count {
                let change = side(chunk.changes[index])
                let (from, to) = (start + change.lowerBound, start + change.upperBound)
                let (first, last) = (max(units.lowerBound, from), min(units.upperBound, to))
                if first < last {
                    words.append((first - units.lowerBound)..<(last - units.lowerBound))
                }
                // One that goes on past this line is looked at again for the next one.
                if to >= units.upperBound {
                    break
                }
                index += 1
            }
            return words
        }
    }
}
