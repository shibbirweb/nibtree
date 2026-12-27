import Foundation

/// Text as `SearchCursor` of CodeMirror compares it: each character by its simplest parts (NFKD), in lower case unless
/// case counts. So "é" is found however it is written, and "e" is found in it.
struct NCodeFindFold {
    /// Where a unit comes from, when some characters have another length than their parts.
    private struct Place {
        let start: Int
        let end: Int
        /// The first and the last unit of their character.
        let isFirst: Bool
        let isLast: Bool
    }

    private(set) var units: [UInt16] = []
    private var places: [Place]?
    private let offset: Int
    private let ignoresCase: Bool
    private var known: [UInt32: [UInt16]] = [:]

    init(_ text: ArraySlice<UInt16>, ignoresCase: Bool, limit: NCodeFindLimit) throws {
        offset = text.startIndex
        self.ignoresCase = ignoresCase
        units.reserveCapacity(text.count)
        var index = text.startIndex
        var last = index
        while index < text.endIndex {
            if index - last > 50_000 {
                last = index
                try limit.check()
            }
            let unit = text[index]
            if unit < 0x80 {
                add(ignoresCase && unit >= 0x41 && unit <= 0x5A ? unit | 0x20 : unit, at: index)
                index += 1
                continue
            }
            var (character, end) = (UInt32(unit), index + 1)
            if UTF16.isLeadSurrogate(unit), end < text.endIndex, UTF16.isTrailSurrogate(text[end]) {
                character = 0x10000 + (UInt32(unit) - 0xD800) << 10 + (UInt32(text[end]) - 0xDC00)
                end += 1
            }
            add(parts(of: character), from: index, to: end)
            index = end
        }
    }

    /// A whole text to look for.
    static func query(_ text: String, ignoresCase: Bool) -> [UInt16] {
        let parts = text.decomposedStringWithCompatibilityMapping
        guard ignoresCase else {
            return Array(parts.utf16)
        }
        return parts.unicodeScalars.flatMap { Array($0.properties.lowercaseMapping.utf16) }
    }

    private mutating func parts(of character: UInt32) -> [UInt16] {
        if let parts = known[character] {
            return parts
        }
        // Half of a pair is only itself.
        let parts = Unicode.Scalar(character).map { Self.query(String($0), ignoresCase: ignoresCase) }
            ?? [UInt16(truncatingIfNeeded: character)]
        known[character] = parts
        return parts
    }

    private mutating func add(_ unit: UInt16, at index: Int) {
        units.append(unit)
        places?.append(Place(start: index, end: index + 1, isFirst: true, isLast: true))
    }

    private mutating func add(_ parts: [UInt16], from start: Int, to end: Int) {
        if places == nil, parts.count != end - start {
            places = units.indices.map { Place(start: offset + $0, end: offset + $0 + 1, isFirst: true, isLast: true) }
        }
        units += parts
        guard places != nil else {
            return
        }
        for index in parts.indices {
            places?.append(Place(start: start, end: end, isFirst: index == 0, isLast: index == parts.count - 1))
        }
    }

    /// The places in the text of the units from `first` to `last`. It is precise when no character is cut in two.
    func match(_ first: Int, _ last: Int) -> (range: Range<Int>, isPrecise: Bool) {
        guard let places else {
            return (offset + first..<offset + last + 1, true)
        }
        return (places[first].start..<places[last].end, places[first].isFirst && places[last].isLast)
    }

    /// The first unit of the next character.
    func next(after unit: Int) -> Int {
        guard let places else {
            return unit + 1
        }
        var next = unit + 1
        while next < places.count, !places[next].isFirst {
            next += 1
        }
        return next
    }
}

/// Finds a text in another one in one go, however often its start comes again (Knuth, Morris and Pratt).
struct NCodeFindPlain: Sendable {
    let units: [UInt16]
    /// For each start of it, how much of its own start it ends with.
    private let borders: [Int]

    init(_ units: [UInt16]) {
        self.units = units
        var (borders, length) = (Array(repeating: 0, count: units.count), 0)
        for index in units.indices.dropFirst() {
            while length > 0, units[index] != units[length] {
                length = borders[length - 1]
            }
            if units[index] == units[length] {
                length += 1
            }
            borders[index] = length
        }
        self.borders = borders
    }

    /// `visit` gets each match, also those that overlap, and says what comes next.
    func each(in text: NCodeFindFold, limit: NCodeFindLimit, _ visit: (Int, Int) -> NCodeFindStep) throws {
        guard !units.isEmpty else {
            return
        }
        let all = text.units
        var (index, length, checked) = (0, 0, 0)
        while index < all.count {
            if index - checked > 100_000 {
                checked = index
                try limit.check()
            }
            while length > 0, all[index] != units[length] {
                length = borders[length - 1]
            }
            if all[index] == units[length] {
                length += 1
            }
            guard length == units.count else {
                index += 1
                continue
            }
            switch visit(index + 1 - length, index) {
            case .stop: return
            case .overlap:
                length = borders[length - 1]
                index += 1
            case .behind:
                length = 0
                index = text.next(after: index)
            }
        }
    }
}

/// What a search does after a match.
enum NCodeFindStep {
    case stop
    /// The next one may begin in it.
    case overlap
    /// The next one begins behind it.
    case behind
}

/// How long a search may take. It also ends when its task is cancelled.
package struct NCodeFindLimit: Sendable {
    /// It took too long.
    package struct Passed: Error {}

    private let end: ContinuousClock.Instant

    package init(_ time: Duration) {
        end = ContinuousClock.now.advanced(by: time)
    }

    package func check() throws {
        try Task.checkCancellation()
        if ContinuousClock.now > end {
            throw Passed()
        }
    }
}
