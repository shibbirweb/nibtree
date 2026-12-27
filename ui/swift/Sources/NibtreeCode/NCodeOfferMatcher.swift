/// How well a word goes with what was typed: `FuzzyMatcher` of `@codemirror/autocomplete`, with its marks.
struct NCodeOfferMatcher {
    private static let notFull = -100
    private static let byWord = -100
    private static let caseFold = -200
    private static let notStart = -700
    private static let gap = -1100
    /// It looks no further into a word.
    private static let most = 200

    private enum Letter {
        case other, upper, lower

        init(_ point: UInt32) {
            if point < 0xFF {
                self = switch point {
                case 48...57, 97...122: .lower
                case 65...90: .upper
                default: .other
                }
                return
            }
            guard let scalar = Unicode.Scalar(point) else {
                self = .other
                return
            }
            let (text, properties) = (String(scalar), scalar.properties)
            self = text != properties.lowercaseMapping ? .upper : text != properties.uppercaseMapping ? .lower : .other
        }
    }

    private let pattern: [UInt16]
    private let points: [UInt32]
    private let folded: [UInt32]
    /// The web keeps this list from word to word without emptying it, which changes what counts as a gap.
    private var hasStarts = false

    init(_ pattern: [UInt16]) {
        self.pattern = pattern
        var (points, folded, place): ([UInt32], [UInt32], Int) = ([], [], 0)
        while place < pattern.count {
            let (point, size) = Self.point(pattern, place)
            points.append(point)
            folded.append(Self.fold(point))
            place += size
        }
        self.points = points
        self.folded = folded
    }

    private static func fold(_ point: UInt32) -> UInt32 {
        guard let scalar = Unicode.Scalar(point) else {
            return point
        }
        let (text, upper) = (String(scalar), scalar.properties.uppercaseMapping)
        return (upper == text ? scalar.properties.lowercaseMapping : upper).unicodeScalars.first?.value ?? point
    }

    private static func point(_ units: [UInt16], _ place: Int) -> (UInt32, size: Int) {
        let unit = units[place]
        if unit & 0xFC00 == 0xD800, place + 1 < units.count, units[place + 1] & 0xFC00 == 0xDC00 {
            return ((UInt32(unit) - 0xD800) << 10 + (UInt32(units[place + 1]) - 0xDC00) + 0x10000, 2)
        }
        return (UInt32(unit), 1)
    }

    /// Nil when it does not go with it.
    mutating func match(_ word: [UInt16]) -> (score: Int, matches: [Range<Int>])? {
        guard !pattern.isEmpty else {
            return (Self.notFull, [])
        }
        guard word.count >= pattern.count else {
            return nil
        }
        if points.count == 1 {
            // One letter only goes with the start.
            let (first, size) = Self.point(word, 0)
            let score = size == word.count ? 0 : Self.notFull
            if first == points[0] {
                return (score, [0..<size])
            }
            return first == folded[0] ? (score + Self.caseFold, [0..<size]) : nil
        }
        let direct = Self.place(of: pattern, in: word)
        if direct == 0 {
            return (word.count == pattern.count ? 0 : Self.notFull, [0..<pattern.count])
        }
        return scan(word, direct: direct)
    }

    private static func place(of pattern: [UInt16], in word: [UInt16]) -> Int? {
        (0...word.count - pattern.count).first { start in
            word[start] == pattern[0] && word[start..<start + pattern.count].elementsEqual(pattern)
        }
    }

    private mutating func scan(_ word: [UInt16], direct: Int?) -> (score: Int, matches: [Range<Int>])? {
        let (count, end) = (points.count, min(word.count, Self.most))
        var any: [Int] = []
        if direct == nil {
            var place = 0
            while place < end, any.count < count {
                let (point, size) = Self.point(word, place)
                if point == points[any.count] || point == folded[any.count] {
                    any.append(place)
                }
                place += size
            }
            guard any.count == count else {
                return nil
            }
        }
        // Letters that start a word in it, and letters beside each other.
        var (starts, isFolded, isTogether): ([Int], Bool, Bool) = ([], false, true)
        var (beside, first, last) = (0, -1, -1)
        let hasLower = word.contains { $0 >= 97 && $0 <= 122 }
        var (place, before) = (0, Letter.other)
        while place < end, starts.count < count {
            let (point, size) = Self.point(word, place)
            if direct == nil, beside < count {
                if point == points[beside] || point == folded[beside] {
                    first = beside == 0 ? place : first
                    last = place + 1
                    beside += 1
                } else {
                    beside = 0
                }
            }
            let letter = Letter(point)
            if place == 0 || (letter == .upper && hasLower) || (before == .other && letter != .other) {
                if points[starts.count] == point {
                    starts.append(place)
                    hasStarts = true
                } else if folded[starts.count] == point {
                    isFolded = true
                    starts.append(place)
                    hasStarts = true
                } else if hasStarts {
                    isTogether = false
                }
            }
            before = letter
            place += size
        }
        let byWord = Self.byWord + (isFolded ? Self.caseFold : 0)
        let isByWord = starts.count == count
        if isByWord, starts[0] == 0, isTogether {
            return (byWord - word.count, ranges(starts, in: word))
        }
        if beside == count, first == 0 {
            return (Self.caseFold - word.count + (last == word.count ? 0 : Self.notFull), [0..<last])
        }
        if let direct {
            return (Self.notStart - word.count, [direct..<direct + pattern.count])
        }
        if beside == count {
            return (Self.caseFold + Self.notStart - word.count, [first..<last])
        }
        if isByWord {
            return (byWord + Self.notStart + (isTogether ? 0 : Self.gap) - word.count, ranges(starts, in: word))
        }
        guard count != 2 else {
            return nil
        }
        return ((any[0] > 0 ? Self.notStart : 0) + Self.caseFold + Self.gap - word.count, ranges(any, in: word))
    }

    /// Letters beside each other are one piece.
    private func ranges(_ places: [Int], in word: [UInt16]) -> [Range<Int>] {
        var ranges: [Range<Int>] = []
        for place in places {
            let end = place + (points.count == pattern.count ? 1 : Self.point(word, place).size)
            if let last = ranges.last, last.upperBound == place {
                ranges[ranges.count - 1] = last.lowerBound..<end
            } else {
                ranges.append(place..<end)
            }
        }
        return ranges
    }
}
