/// What a code editor knows of its text while somebody types: asked for piece by piece, as a copy of a long text is too
/// slow for each letter. The inks tell strings and comments from code. One that is not known yet counts as code.
package struct NCodeSource {
    package let length: Int
    /// Where each line starts.
    package let starts: [Int]
    private let units: (Range<Int>) -> [UInt16]
    private let tones: (Range<Int>) -> [NCodeInk.Tone?]

    package init(
        length: Int, starts: [Int], units: @escaping (Range<Int>) -> [UInt16],
        tones: @escaping (Range<Int>) -> [NCodeInk.Tone?]
    ) {
        self.length = length
        self.starts = starts
        self.units = units
        self.tones = tones
    }

    /// A whole text with its inks.
    package init(_ text: String, of language: NCodeLanguage) {
        let (all, inks) = (Array(text.utf16), NCodeHighlight.inks(text, of: language))
        self.init(
            length: all.count, starts: NCodeStarts.all(in: all), units: { Array(all[$0]) },
            tones: { range in inks[range].map { $0.tone } })
    }

    // MARK: Pieces

    /// The units of a range, as far as the text goes.
    package func slice(_ range: Range<Int>) -> [UInt16] {
        let range = range.clamped(to: 0..<length)
        return range.isEmpty ? [] : units(range)
    }

    func unit(_ place: Int) -> UInt16? { slice(place..<place + 1).first }

    package func tones(in range: Range<Int>) -> [NCodeInk.Tone?] {
        let range = range.clamped(to: 0..<length)
        return range.isEmpty ? [] : tones(range)
    }

    func tone(_ place: Int) -> NCodeInk.Tone? { tones(in: place..<place + 1).first ?? nil }

    /// The letter after a place; nil at the end.
    func scalar(after place: Int) -> Unicode.Scalar? {
        String(decoding: slice(place..<place + 2), as: UTF16.self).unicodeScalars.first
    }

    func scalar(before place: Int) -> Unicode.Scalar? {
        String(decoding: slice(max(0, place - 2)..<max(0, place)), as: UTF16.self).unicodeScalars.last
    }

    // MARK: Lines

    package func line(at place: Int) -> Int {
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

    /// The units of a line without its end.
    func range(ofLine line: Int) -> Range<Int> {
        starts[line]..<(line + 1 < starts.count ? starts[line + 1] - 1 : length)
    }

    /// The space a line starts with.
    func lead(ofLine line: Int) -> [UInt16] {
        let range = range(ofLine: line)
        // Nobody indents that far, and a line may be a whole file.
        return Array(slice(range.clamped(to: range.lowerBound..<range.lowerBound + 1000)).prefix { $0.isSpace })
    }

    // MARK: Brackets

    /// Goes back from a place until `visit` returns true: each unit with its place, but not those in strings and
    /// comments. Returns the place where it stopped.
    func back(
        from place: Int, to end: Int = 0, _ visit: (_ unit: UInt16, _ place: Int) -> Bool
    ) -> Int? {
        var stop = min(place, length)
        while stop > end {
            let start = max(end, stop - 2000)
            let (units, tones) = (slice(start..<stop), tones(in: start..<stop))
            for index in units.indices.reversed() {
                guard tones[index] != .string, tones[index] != .comment else {
                    continue
                }
                if visit(units[index], start + index) {
                    return start + index
                }
            }
            stop = start
        }
        return nil
    }

    /// The opening bracket that a place is in: the first before it that nothing closes.
    func opener(before place: Int) -> Int? {
        var depth = 0
        return back(from: place) { unit, _ in
            if NCodeBrackets.closers.contains(unit) {
                depth += 1
            } else if NCodeBrackets.closer(of: unit) != nil {
                depth -= 1
            }
            return depth < 0
        }
    }

    /// The line where the statement of a bracket begins: further up when the bracket's own line begins inside others,
    /// as the last line of a long condition does.
    func firstLine(of opener: Int) -> Int {
        var (place, line) = (opener, line(at: opener))
        while line > 0 {
            var depth = 0
            _ = back(from: place, to: starts[line]) { unit, _ in
                if NCodeBrackets.closers.contains(unit) {
                    depth += 1
                } else if depth > 0, NCodeBrackets.closer(of: unit) != nil {
                    depth -= 1
                }
                return false
            }
            guard depth > 0 else {
                return line
            }
            var next: Int? = starts[line]
            for _ in 0..<depth {
                next = next.flatMap { self.opener(before: $0) }
            }
            guard let next else {
                return line
            }
            (place, line) = (next, self.line(at: next))
        }
        return line
    }
}
