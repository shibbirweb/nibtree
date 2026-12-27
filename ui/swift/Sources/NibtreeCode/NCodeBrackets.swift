/// Brackets that belong together (`bracketMatching` of `@codemirror/language`).
package enum NCodeBrackets {
    static let pairs: [(open: UInt16, close: UInt16)] = [
        (UInt16(ascii: "("), UInt16(ascii: ")")), (UInt16(ascii: "["), UInt16(ascii: "]")),
        (UInt16(ascii: "{"), UInt16(ascii: "}")),
    ]
    static let closers = Set(pairs.map(\.close))
    /// CodeMirror's `maxScanDistance`.
    static let reach = 10_000

    static func closer(of unit: UInt16) -> UInt16? { pairs.first { $0.open == unit }?.close }

    /// A bracket beside a caret and where its other side is.
    package struct Match: Equatable, Sendable {
        package let place: Int
        /// The other one; nil when nothing closes or opens it.
        package let other: Int?
        /// False when the other one is of another kind, or missing.
        package let isMatched: Bool
    }

    /// The bracket before a caret, else the one after it. One in a string belongs to one in a string.
    package static func match(at caret: Int, in source: NCodeSource) -> Match? {
        let around = source.slice(max(0, caret - 1)..<caret + 1)
        let before = caret > 0 ? around.first : nil
        let after = caret < source.length ? around.last : nil
        for (unit, place) in [(before, caret - 1), (after, caret)] {
            guard let unit else {
                continue
            }
            if closers.contains(unit) || closer(of: unit) != nil {
                return match(unit, at: place, in: source)
            }
        }
        return nil
    }

    private static func match(_ unit: UInt16, at place: Int, in source: NCodeSource) -> Match? {
        let kind = Kind(source.tone(place))
        let isForward = closer(of: unit) != nil
        let end = isForward ? min(source.length, place + reach) : max(0, place + 1 - reach)
        let range = isForward ? place..<end : end..<place + 1
        let (units, tones) = (source.slice(range), source.tones(in: range))
        var depth = 0
        for step in units.indices {
            let index = isForward ? step : units.count - 1 - step
            let isCloser = closers.contains(units[index])
            guard isCloser || closer(of: units[index]) != nil, Kind(tones[index]) == kind else {
                continue
            }
            depth += isCloser == isForward ? -1 : 1
            if depth == 0 {
                let (open, close) = isForward ? (unit, units[index]) : (units[index], unit)
                return Match(
                    place: place, other: range.lowerBound + index, isMatched: closer(of: open) == close)
            }
        }
        // Past its reach nobody knows, and nothing is said.
        let isWhole = isForward ? end == source.length : end == 0
        return isWhole ? Match(place: place, other: nil, isMatched: false) : nil
    }

    private enum Kind {
        case code, string, comment

        init(_ tone: NCodeInk.Tone?) {
            self = tone == .string ? .string : tone == .comment ? .comment : .code
        }
    }
}
