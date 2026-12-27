/// Bracket pair colors: each pair has a color by how deep it is in others (`src/lib/editor/bracketDepth.ts`). The web
/// asks its syntax tree which brackets are code; here the inks say it, so there is no second reader of the text.
package enum NCodeDepth {
    /// How many colors there are; deeper down they repeat.
    package static let colors = 3

    /// A bracket with its color, counted from 0; nil when nothing opened it.
    package struct Bracket: Hashable, Sendable {
        package let place: Int
        package let color: Int?

        package init(place: Int, color: Int?) {
            self.place = place
            self.color = color
        }
    }

    /// Goes over some units with the brackets that are open before them. Returns those open after them.
    package static func walk(
        _ units: [UInt16], tones: [NCodeInk.Tone?], from start: Int, depth: Int,
        _ visit: ((Bracket) -> Void)? = nil
    ) -> Int {
        var depth = depth
        for (index, unit) in units.enumerated() {
            // All six are signs of ASCII, and few units are any of them.
            guard unit == 40 || unit == 41 || unit == 91 || unit == 93 || unit == 123 || unit == 125 else {
                continue
            }
            let tone = tones[index]
            guard tone != .string, tone != .comment else {
                continue
            }
            if unit == 40 || unit == 91 || unit == 123 {
                visit?(Bracket(place: start + index, color: depth % colors))
                depth += 1
            } else if depth == 0 {
                visit?(Bracket(place: start + index, color: nil))
            } else {
                depth -= 1
                visit?(Bracket(place: start + index, color: depth % colors))
            }
        }
        return depth
    }
}

/// How many brackets are open at the start of every so many lines, so that nothing above the screen is read again.
package struct NCodeDepths: Sendable {
    package static let step = 64
    /// Of line 0, `step`, two steps and so on, as far as anybody asked.
    private var known = [0]

    package init() {}

    /// For the tests: how many are known.
    package var count: Int { known.count }

    /// The text or its inks changed from this line on.
    package mutating func forget(from line: Int) {
        let kept = max(0, line) / Self.step + 1
        if kept < known.count {
            known.removeLast(known.count - kept)
        }
    }

    /// The brackets of some lines with their colors, in the order of the text.
    package mutating func brackets(in lines: Range<Int>, of source: NCodeSource) -> [NCodeDepth.Bracket] {
        let lines = lines.clamped(to: 0..<source.starts.count)
        guard !lines.isEmpty else {
            return []
        }
        while known.count <= lines.lowerBound / Self.step {
            let first = (known.count - 1) * Self.step
            known.append(Self.walk(first..<first + Self.step, of: source, depth: known[known.count - 1]))
        }
        let block = lines.lowerBound / Self.step
        let depth = Self.walk(block * Self.step..<lines.lowerBound, of: source, depth: known[block])
        var found: [NCodeDepth.Bracket] = []
        _ = Self.walk(lines, of: source, depth: depth) { found.append($0) }
        return found
    }

    private static func walk(
        _ lines: Range<Int>, of source: NCodeSource, depth: Int, _ visit: ((NCodeDepth.Bracket) -> Void)? = nil
    ) -> Int {
        guard !lines.isEmpty else {
            return depth
        }
        let end = lines.upperBound < source.starts.count ? source.starts[lines.upperBound] : source.length
        let range = source.starts[lines.lowerBound]..<end
        return NCodeDepth.walk(
            source.slice(range), tones: source.tones(in: range), from: range.lowerBound, depth: depth, visit)
    }
}
