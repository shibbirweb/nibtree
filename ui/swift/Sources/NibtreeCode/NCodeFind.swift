import Foundation

/// What somebody looks for in a text, and what is put in its place (`SearchQuery` of `@codemirror/search`).
package struct NCodeFindQuery: Hashable, Sendable {
    package var text: String
    package var replacement: String
    package var matchesCase: Bool
    package var wholeWords: Bool
    package var isPattern: Bool

    package init(
        _ text: String = "", replacement: String = "", matchesCase: Bool = false, wholeWords: Bool = false,
        isPattern: Bool = false
    ) {
        self.text = text
        self.replacement = replacement
        self.matchesCase = matchesCase
        self.wholeWords = wholeWords
        self.isPattern = isPattern
    }

    /// The same search, whatever is put in.
    package func finds(as other: NCodeFindQuery) -> Bool {
        var other = other
        other.replacement = replacement
        return self == other
    }
}

/// A text as it was when a search began, which any thread may read.
package struct NCodeFindText: Sendable {
    package let units: [UInt16]
    /// Where each line starts.
    package let starts: [Int]

    package init(_ units: [UInt16], starts: [Int]) {
        self.units = units
        self.starts = starts
    }

    package init(_ text: String) {
        let units = Array(text.utf16)
        self.init(units, starts: NCodeStarts.all(in: units))
    }

    func line(at place: Int) -> Int {
        var (low, high) = (0, starts.count - 1)
        while low < high {
            let middle = (low + high + 1) / 2
            if starts[middle] <= place {
                low = middle
            } else {
                high = middle - 1
            }
        }
        return low
    }

    /// Without its end.
    func units(ofLine line: Int) -> Range<Int> {
        starts[line]..<(line + 1 < starts.count ? starts[line + 1] - 1 : units.count)
    }

    func string(_ range: Range<Int>) -> String { String(decoding: units[range], as: UTF16.self) }
}

package struct NCodeMatch: Equatable, Sendable {
    package let range: Range<Int>
    /// False when it begins or ends in a character, as "e" does in "é". Such a match is shown and never replaced.
    package let isPrecise: Bool
    /// The texts of a pattern's groups, from 1; nil for one without a text.
    package let groups: [Range<Int>?]

    init(_ range: Range<Int>, isPrecise: Bool = true, groups: [Range<Int>?] = []) {
        self.range = range
        self.isPrecise = isPrecise
        self.groups = groups
    }
}

/// A search that can be run, on any thread. It finds what the current app finds, see `CodeFindTests`.
package struct NCodeFind: Sendable {
    private enum Kind {
        case plain(NCodeFindPlain)
        case pattern(NCodeFindPattern)
    }

    package let query: NCodeFindQuery
    /// Matches to leave out (Exclude).
    package var excluded: Set<Range<Int>> = []
    private let words: NCodeWords
    private let kind: Kind
    let replacement: NCodeFindReplacement

    /// Nil for an empty search; throws an `NCodeFindProblem` for a pattern that means nothing.
    package init?(_ query: NCodeFindQuery, words: NCodeWords) throws {
        guard !query.text.isEmpty else {
            return nil
        }
        self.query = query
        self.words = words
        if query.isPattern {
            let pattern = try NCodeFindPattern(query.text, ignoresCase: !query.matchesCase)
            kind = .pattern(pattern)
            replacement = NCodeFindReplacement(pattern: query.replacement, groupCount: pattern.groupCount)
        } else {
            kind = .plain(NCodeFindPlain(NCodeFindFold.query(query.text, ignoresCase: !query.matchesCase)))
            replacement = NCodeFindReplacement(plain: query.replacement)
        }
    }

    private func counts(_ range: Range<Int>, in text: NCodeFindText) -> Bool {
        if !excluded.isEmpty, excluded.contains(range) {
            return false
        }
        return !query.wholeWords || range.isEmpty
            || (words.isEdge(range.lowerBound, in: text.units) && words.isEdge(range.upperBound, in: text.units))
    }

    // MARK: Going through a text

    /// Goes through the matches in a range until `visit` returns false. `overlaps`: also those that begin in the one
    /// before, for a plain text.
    package func each(
        in text: NCodeFindText, _ range: Range<Int>, overlaps: Bool = false, limit: NCodeFindLimit,
        _ visit: (NCodeMatch) -> Bool
    ) throws {
        let range = range.clamped(to: 0..<text.units.count)
        switch kind {
        case .plain(let plain):
            let ignoresCase = !query.matchesCase
            let fold = try NCodeFindFold(text.units[range], ignoresCase: ignoresCase, limit: limit)
            try plain.each(in: fold, limit: limit) { first, last in
                let match = fold.match(first, last)
                guard counts(match.range, in: text) else {
                    return .overlap
                }
                guard visit(NCodeMatch(match.range, isPrecise: match.isPrecise)) else {
                    return .stop
                }
                return overlaps ? .overlap : .behind
            }
        case .pattern(let pattern):
            try withoutActuallyEscaping(visit) { visit in
                let search = NCodeFindRun(text: text, limit: limit) { match in
                    counts(match.range, in: text) ? visit(match) : nil
                }
                try search.run(pattern, in: range)
            }
        }
    }

    /// All matches, and whether there are more than `most`.
    package func all(
        in text: NCodeFindText, most: Int = .max, limit: NCodeFindLimit
    ) throws -> (matches: [NCodeMatch], isCut: Bool) {
        var (found, isCut): ([NCodeMatch], Bool) = ([], false)
        try each(in: text, 0..<text.units.count, limit: limit) { match in
            if found.count == most {
                isCut = true
                return false
            }
            found.append(match)
            return true
        }
        return (found, isCut)
    }

    /// The first match from a place on, else the first of all. One that is empty and `last` is left out: Next goes on
    /// from there.
    package func first(
        from place: Int, in text: NCodeFindText, not last: Range<Int>? = nil, limit: NCodeFindLimit
    ) throws -> NCodeMatch? {
        var found: NCodeMatch?
        for range in [place..<max(place, text.units.count), 0..<text.units.count] where found == nil {
            try each(in: text, range, limit: limit) { match in
                if match.range.isEmpty, match.range == last {
                    return true
                }
                found = match
                return false
            }
        }
        return found
    }

    /// The last match that ends before a place, else the last of all.
    package func last(
        before place: Int, in text: NCodeFindText, not last: Range<Int>? = nil, limit: NCodeFindLimit
    ) throws -> NCodeMatch? {
        let end = text.units.count
        return try self.last(to: place, in: text, not: last, limit) ?? self.last(to: end, in: text, not: nil, limit)
    }

    private func last(
        to place: Int, in text: NCodeFindText, not last: Range<Int>?, _ limit: NCodeFindLimit
    ) throws -> NCodeMatch? {
        var found: NCodeMatch?
        let note = { (match: NCodeMatch) -> Bool in
            if match.range.upperBound <= place, !(match.range.isEmpty && match.range == last) {
                found = match
            }
            return match.range.lowerBound <= place
        }
        guard case .pattern(let pattern) = kind, !pattern.goesOverLines else {
            // A pattern sees what is behind the place, as `$` must.
            let end = query.isPattern ? text.units.count : place
            try each(in: text, 0..<end, overlaps: true, limit: limit, note)
            return found
        }
        var line = text.line(at: min(place, text.units.count))
        while found == nil, line >= 0 {
            try each(in: text, text.units(ofLine: line), limit: limit, note)
            line -= 1
        }
        return found
    }
}

extension NCodeWords {
    /// Not between two letters of a word.
    func isEdge(_ place: Int, in text: [UInt16]) -> Bool {
        !(hasWord(before: place, text) && hasWord(after: place, text))
    }

    /// The letter before a place, with the accents that belong to it.
    private func hasWord(before place: Int, _ text: [UInt16]) -> Bool {
        var place = place
        while place > 0 {
            let (scalar, start) = before(place, text)
            if isWord(scalar) {
                return true
            }
            guard scalar.properties.isGraphemeExtend else {
                return false
            }
            place = start
        }
        return false
    }

    private func hasWord(after place: Int, _ text: [UInt16]) -> Bool {
        var place = place
        while place < text.count {
            let (scalar, end) = after(place, text)
            if isWord(scalar) {
                return true
            }
            guard end < text.count, after(end, text).scalar.properties.isGraphemeExtend else {
                return false
            }
            place = end
        }
        return false
    }
}
