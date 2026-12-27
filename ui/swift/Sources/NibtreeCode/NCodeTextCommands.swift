/// The commands of the Code menu that CodeMirror does not have (`src/lib/editor/textCommands.ts`).
extension NCodeEdits {
    /// Duplicate Line or Selection: a selection is copied right after itself, a caret copies its line below.
    package func duplicated() -> NCodeEdit? {
        each { caret in
            guard caret.isEmpty else {
                let words = string(caret.range)
                return Put(
                    range: caret.range.upperBound..<caret.range.upperBound, text: words,
                    caret: caret.over(0..<caret.range.count))
            }
            let line = units(of: line(at: caret.head))
            let words = "\n" + string(line)
            return Put(
                range: line.upperBound..<line.upperBound, text: words,
                caret: NCodeCaret(1 + line.count - (line.upperBound - caret.head)))
        }
    }

    /// Join Lines: a caret joins its line with the next one, a selection every line it touches. The line end and the
    /// space around it become one space, or none next to a blank line.
    package func joined() -> NCodeEdit? {
        var joins: [Int] = []
        for caret in carets.all {
            let first = line(at: caret.range.lowerBound)
            let last = line(at: caret.range.upperBound)
            let own = first == last ? first..<min(first + 1, starts.count - 1) : first..<last
            joins += own.filter { $0 > joins.last ?? -1 }
        }
        var (changes, end): ([NCodeChange], Int) = ([], 0)
        for index in joins {
            let (line, next) = (units(of: index), units(of: index + 1))
            let isBlank = lead(line) == line.count || lead(next) == next.count
            // A blank line between two joins gives its units to the first.
            let start = max(end, trimmedEnd(line))
            end = max(start, next.lowerBound + lead(next))
            changes.append(NCodeChange(start..<end, isBlank ? "" : " "))
        }
        let moves = NCodeChanges(changes)
        let known = Set(joins)
        let next = carets.all.map { caret in
            guard caret.isEmpty else {
                return NCodeCaret(anchor: moves.moved(caret.anchor), head: moves.moved(caret.head))
            }
            // To where the lines meet, after the words of its own.
            let line = line(at: caret.head)
            return NCodeCaret(moves.moved(known.contains(line) ? trimmedEnd(units(of: line)) : caret.head))
        }
        return edit(changes, NCodeCarets(next, main: carets.mainIndex))
    }

    /// Where the words of a line end.
    private func trimmedEnd(_ line: Range<Int>) -> Int {
        text[line].lastIndex { !$0.isSpace }.map { $0 + 1 } ?? line.lowerBound
    }

    /// Toggle Case: upper case when there is a lower case letter, else lower case. A caret works on its word.
    package func caseToggled() -> NCodeEdit? {
        let words = NCodeWords(language)
        var end = 0
        return each { caret in
            guard let range = caret.isEmpty ? words.word(at: caret.head, in: text) : caret.range,
                range.lowerBound >= end
            else {
                return nil
            }
            let old = string(range)
            let (upper, lower) = (old.uppercased(), old.lowercased())
            let new = Self.isSame(old, upper) ? lower : upper
            if Self.isSame(old, new) {
                return nil
            }
            end = range.upperBound
            let length = new.utf16.count
            return Put(
                range: range, text: new,
                caret: caret.isEmpty
                    ? NCodeCaret(min(caret.head - range.lowerBound, length)) : caret.over(0..<length))
        }
    }

    /// Unit by unit: Swift takes two spellings of an accent for the same.
    private static func isSame(_ one: String, _ other: String) -> Bool { one.utf16.elementsEqual(other.utf16) }

    /// Sort Lines: the lines of each selection, or all of them when nothing is selected, by their units, so the order
    /// never depends on the language of the system.
    package func sorted() -> NCodeEdit? {
        var spans: [ClosedRange<Int>] = []
        for caret in carets.all where !caret.isEmpty {
            let lines = lines(of: caret)
            if let last = spans.last, lines.lowerBound <= last.upperBound {
                spans[spans.count - 1] = last.lowerBound...max(last.upperBound, lines.upperBound)
            } else {
                spans.append(lines)
            }
        }
        if carets.all.allSatisfy(\.isEmpty) {
            spans = [0...starts.count - 1]
        }
        var (changes, next): ([NCodeChange], [NCodeCaret]) = ([], [])
        for span in spans where span.count > 1 {
            let lines = span.map { units(of: $0) }
            // The place decides between two that are the same, so the order is always the same.
            let sorted = lines.sorted { one, other in
                if text[one].elementsEqual(text[other]) {
                    return one.lowerBound < other.lowerBound
                }
                return text[one].lexicographicallyPrecedes(text[other])
            }
            let range = units(of: span)
            next.append(NCodeCaret(range))
            if sorted != lines {
                let units = Array(sorted.map { text[$0] }.joined(separator: [UInt16.newline]))
                changes.append(NCodeChange(range, String(decoding: units, as: UTF16.self)))
            }
        }
        return edit(changes, NCodeCarets(next))
    }

    // MARK: Occurrences

    /// Select Next Occurrence (`selectNextOccurrence` of `@codemirror/search`): a caret takes its word; then each time
    /// the next place with the same units, after the last selection and round at the end. When a whole word is
    /// selected, only whole words. Nil when there is no other. `place` is the end of what is new, to scroll to.
    package func nextOccurrence() -> (carets: NCodeCarets, place: Int)? {
        let words = NCodeWords(language)
        if carets.all.contains(where: \.isEmpty) {
            let taken = NCodeCarets(
                carets.all.map { caret in
                    words.word(at: caret.head, in: text).map { NCodeCaret($0) } ?? NCodeCaret(caret.head)
                }, main: carets.mainIndex)
            return taken == carets ? nil : (taken, taken.main.head)
        }
        let first = Array(text[carets.all[0].range])
        guard carets.all.allSatisfy({ text[$0.range].elementsEqual(first) }) else {
            return nil
        }
        let main = carets.main.range
        let isWord = words.word(at: carets.main.head, in: text) == main
        let last = carets.all[carets.all.count - 1].range
        func fits(_ place: Int) -> Bool {
            !isWord || words.word(at: place, in: text) == place..<place + first.count
        }
        let taken = Set(carets.all.map(\.range.lowerBound))
        let found = find(first, in: last.upperBound..<text.count, fits)
            ?? find(first, in: 0..<max(0, last.lowerBound - 1)) { !taken.contains($0) && fits($0) }
        return found.map { place in
            let range = place..<place + first.count
            return (carets.adding(NCodeCaret(range), isMain: false), range.upperBound)
        }
    }

    private func find(_ units: [UInt16], in range: Range<Int>, _ fits: (Int) -> Bool) -> Int? {
        var place = range.lowerBound
        while place + units.count <= range.upperBound {
            if text[place] == units[0], text[place..<place + units.count].elementsEqual(units), fits(place) {
                return place
            }
            place += 1
        }
        return nil
    }

    // MARK: The clipboard

    /// What Copy and Cut take (`copiedRange` of `@codemirror/view`): the selections with a line end between them, or
    /// the whole lines of the carets when nothing is selected.
    package func copied() -> (text: String, ranges: [Range<Int>], isWholeLines: Bool) {
        let selections = carets.all.filter { !$0.isEmpty }.map(\.range)
        guard selections.isEmpty else {
            return (selections.map(string).joined(separator: "\n"), selections, false)
        }
        var lines: [Int] = []
        for caret in carets.all {
            let line = line(at: caret.head)
            if line != lines.last {
                lines.append(line)
            }
        }
        let ranges = lines.map { units(of: $0) }
        return (
            ranges.map(string).joined(separator: "\n"),
            ranges.map { $0.lowerBound..<min(text.count, $0.upperBound + 1) }, true
        )
    }

    /// Cut: `copied` tells which units go.
    package func removed(_ ranges: [Range<Int>]) -> NCodeEdit? {
        let changes = ranges.map { NCodeChange($0, "") }
        return edit(changes, carets.moved(by: NCodeChanges(changes)))
    }

    /// Paste (`doPaste`): of as many lines as there are carets each gets one, else each gets all. `isWholeLines`: the
    /// text was copied without a selection, so it goes above the line.
    package func pasted(_ words: String, isWholeLines: Bool) -> NCodeEdit? {
        let lines = words.utf16.split(separator: .newline, omittingEmptySubsequences: false)
            .map { String(decoding: $0, as: UTF16.self) }
        let isByLine = lines.count == carets.all.count
        guard isWholeLines, carets.all.allSatisfy(\.isEmpty) else {
            var next = lines.makeIterator()
            return each { Put(range: $0.range, text: isByLine ? next.next() ?? "" : words) }
        }
        var (changes, last): ([NCodeChange], Int) = ([], -1)
        for caret in carets.all {
            let line = line(at: caret.head)
            if line != last {
                changes.append(NCodeChange(at: starts[line], (isByLine ? lines[changes.count] : words) + "\n"))
                last = line
            }
        }
        return edit(changes, carets.moved(by: NCodeChanges(changes), after: true))
    }
}
