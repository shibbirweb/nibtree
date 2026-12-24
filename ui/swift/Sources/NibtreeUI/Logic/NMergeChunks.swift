import CoreGraphics

/// One of a merge's three panes.
enum NMergePane: String, CaseIterable, Sendable {
    case left, result, right
}

/// One change of a 3-way merge: its lines in each pane, counted from 0. An empty range is a gap before that line.
public struct NMergeChunk: Equatable, Sendable {
    public let kind: NChunkKind
    public let left, result, right: Range<Int>

    public init(kind: NChunkKind, left: Range<Int>, result: Range<Int>, right: Range<Int>) {
        self.kind = kind
        self.left = left
        self.result = result
        self.right = right
    }

    subscript(pane: NMergePane) -> Range<Int> {
        switch pane {
        case .left: left
        case .result: result
        case .right: right
        }
    }
}

/// A chunk's color in one pane: over `lines`, with a line on top and one below. A chunk that goes on past the last
/// line of the text has none below.
struct NMergeTint: Equatable, Sendable {
    let kind: NChunkKind
    let lines: Range<Int>
    let isClosed: Bool

    /// The tints of a pane whose text has `count` lines. A gap has none: only its ribbon shows it.
    static func all(_ chunks: [NMergeChunk], in pane: NMergePane, count: Int) -> [NMergeTint] {
        chunks.compactMap { chunk in
            let range = chunk[pane]
            let start = max(0, range.lowerBound)
            let end = min(range.upperBound, count)
            guard start < end else {
                return nil
            }
            return NMergeTint(kind: chunk.kind, lines: start..<end, isClosed: range.upperBound <= count)
        }
    }
}

/// How far a pane is scrolled, and how many lines its text has.
struct NMergeExtent: Equatable, Sendable {
    var scroll: CGFloat = 0
    var lines: Int
}

struct NMergeExtents: Equatable, Sendable {
    var left, result, right: NMergeExtent

    subscript(pane: NMergePane) -> NMergeExtent {
        switch pane {
        case .left: left
        case .result: result
        case .right: right
        }
    }
}

/// Where the rows of a merge's panes are: the web's `span` and `measure` in MergeView.svelte.
struct NMergeRows: Equatable, Sendable {
    /// A row's height.
    let height: CGFloat
    /// The room above the first row.
    let padding: CGFloat

    /// The top of a line from the pane's top; past the text, the bottom of its last line.
    func top(_ line: Int, in extent: NMergeExtent) -> CGFloat {
        padding - extent.scroll + CGFloat(min(max(line, 0), extent.lines)) * height
    }

    func span(_ range: Range<Int>, in extent: NMergeExtent) -> (top: CGFloat, bottom: CGFloat) {
        let start = top(range.lowerBound, in: extent)
        return (start, range.isEmpty ? start : top(range.upperBound - 1, in: extent) + height)
    }

    /// The ribbons between two panes, one for each chunk, with the chunk's place in the list as `index`.
    func ribbons(
        _ chunks: [NMergeChunk], from first: NMergePane, to second: NMergePane, in extents: NMergeExtents
    ) -> [NConnectorRibbon] {
        chunks.enumerated().map { index, chunk in
            let a = span(chunk[first], in: extents[first])
            let b = span(chunk[second], in: extents[second])
            return NConnectorRibbon(
                index: index, kind: chunk.kind, aTop: a.top, aBottom: a.bottom, bTop: b.top, bBottom: b.bottom)
        }
    }
}
