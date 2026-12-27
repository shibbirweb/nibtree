/// What a mark on the scroll bar or beside a line stands for.
public enum NCodeMarkKind: String, CaseIterable, Sendable {
    case added, modified, deleted, conflict, find
}

/// Lines that are marked on the scroll bar, counted from 0. An empty range stands between two lines, as for lines that
/// are gone.
public struct NCodeLineMark: Hashable, Sendable {
    public let lines: Range<Int>
    public let kind: NCodeMarkKind

    public init(_ lines: Range<Int>, _ kind: NCodeMarkKind) {
        self.lines = lines
        self.kind = kind
    }
}

/// One stretch of color on the strip beside the scroll bar (`layoutTicks` of `src/lib/editor/scrollMarkers.ts`).
package struct NCodeTick: Equatable, Sendable {
    package let top: Double
    package var height: Double
    package let kind: NCodeMarkKind
    /// Where a click goes.
    package let line: Int

    /// Lower than that nobody hits it.
    static let least = 3.0

    package init(top: Double, height: Double, kind: NCodeMarkKind, line: Int) {
        self.top = top
        self.height = height
        self.kind = kind
        self.line = line
    }

    package var words: String {
        let name = kind.rawValue
        return "\(name.prefix(1).uppercased())\(name.dropFirst()) at line \(line + 1)"
    }

    /// `box` gives the top and the bottom of a line in the text, `total` is the height of all of it and `track` that
    /// of the strip. Ticks of one kind that would touch are one.
    package static func all(
        _ marks: [NCodeLineMark], lineCount: Int, total: Double, track: Double,
        box: (Int) -> (top: Double, bottom: Double)
    ) -> [NCodeTick] {
        let scale = track / max(1, total)
        var ticks: [NCodeTick] = []
        for mark in marks {
            let line = min(mark.lines.lowerBound, lineCount - 1)
            let top = box(line).top
            let bottom = mark.lines.isEmpty ? top : box(min(mark.lines.upperBound, lineCount) - 1).bottom
            let tick = NCodeTick(
                top: top * scale, height: max(least, (bottom - top) * scale), kind: mark.kind, line: line)
            if let last = ticks.last, last.kind == tick.kind, tick.top <= last.top + last.height + 1 {
                ticks[ticks.count - 1].height = max(last.height, tick.top + tick.height - last.top)
            } else {
                ticks.append(tick)
            }
        }
        return ticks
    }
}

/// Marks that stay on their text through edits, until new ones come.
package struct NCodeMarkPlaces: Equatable, Sendable {
    private struct Place: Equatable {
        var start: Int
        /// The start of the last line; nil when nothing is between.
        var last: Int?
        let kind: NCodeMarkKind
    }

    private var places: [Place] = []

    package init() {}

    package init(_ marks: [NCodeLineMark], starts: [Int]) {
        places = marks.map { mark in
            let line = min(max(0, mark.lines.lowerBound), starts.count - 1)
            let last = min(mark.lines.upperBound, starts.count) - 1
            return Place(
                start: starts[line], last: mark.lines.isEmpty ? nil : starts[max(line, last)], kind: mark.kind)
        }
    }

    package var isEmpty: Bool { places.isEmpty }

    /// Lines put in right before a mark push it down.
    package mutating func move(by swaps: [NCodeSwap]) {
        guard !places.isEmpty else {
            return
        }
        for changes in NCodeChanges(swaps: swaps).map({ [$0] }) ?? swaps.compactMap({ NCodeChanges(swaps: [$0]) }) {
            for index in places.indices {
                places[index].start = changes.moved(places[index].start, after: true)
                places[index].last = places[index].last.map { changes.moved($0, after: true) }
            }
        }
    }

    package func marks(line: (Int) -> Int) -> [NCodeLineMark] {
        places.map { place in
            let first = line(place.start)
            return NCodeLineMark(first..<(place.last.map { max(first, line($0)) + 1 } ?? first), place.kind)
        }
    }
}
