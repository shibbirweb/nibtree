/// How many matches there are, and which one is selected (`findModel.ts`).
package struct NCodeFindCount: Equatable, Sendable {
    /// The counter stops here, so that typing stays fast in a long text.
    package static let most = 10_000
    /// So many matches can be selected at once.
    package static let mostSelected = 1000

    package let total: Int
    /// There are more.
    package let isCut: Bool
    /// From 1.
    package let current: Int?

    package init(total: Int = 0, isCut: Bool = false, current: Int? = nil) {
        self.total = total
        self.isCut = isCut
        self.current = current
    }

    /// `ranges` are in the order of the text.
    package init(_ ranges: [Range<Int>], isCut: Bool, selection: Range<Int>) {
        let index = ranges.place(of: selection)
        self.init(
            total: ranges.count, isCut: isCut,
            current: index < ranges.count && ranges[index] == selection ? index + 1 : nil)
    }

    /// "3/12", "12 results", "0 results" or "10000+".
    package var words: String {
        let all = "\(total)\(isCut ? "+" : "")"
        if let current {
            return "\(current)/\(all)"
        }
        return isCut ? all : "\(all) \(total == 1 ? "result" : "results")"
    }
}

extension [Range<Int>] {
    /// The index of the first range that begins with this one or behind it. They are in the order of the text.
    package func place(of range: Range<Int>) -> Int {
        var (low, high) = (0, count)
        while low < high {
            let middle = (low + high) / 2
            if (self[middle].lowerBound, self[middle].upperBound) < (range.lowerBound, range.upperBound) {
                low = middle + 1
            } else {
                high = middle
            }
        }
        return low
    }
}

extension NCodeFindQuery {
    /// A longer selection is not what somebody looks for.
    package static let longestSelection = 500

    /// The text to look for that a selection gives: a short one in one line. In a pattern its signs mean themselves.
    package static func text(ofSelection words: String, isPattern: Bool) -> String? {
        guard !words.isEmpty, words.utf16.count <= longestSelection,
            !words.utf16.contains(where: { $0 == 10 || $0 == 13 })
        else {
            return nil
        }
        guard isPattern else {
            return words
        }
        var written = String.UnicodeScalarView()
        for scalar in words.unicodeScalars {
            if ".*+?^${}()|[]\\".unicodeScalars.contains(scalar) {
                written.append("\\")
            }
            written.append(scalar)
        }
        return String(written)
    }
}

/// Select All Occurrences without a search.
package enum NCodeOccurrences: Equatable, Sendable {
    /// Nothing is selected, and the caret is in no word.
    case none
    case tooMany
    /// `main` is the index of the one that was selected.
    case found([Range<Int>], main: Int)

    /// Every place with the text of the selection, or with the word at the caret as a whole word.
    package init(
        of selection: Range<Int>, in text: NCodeFindText, words: NCodeWords, most: Int = NCodeFindCount.mostSelected,
        limit: NCodeFindLimit
    ) throws {
        var looked = selection
        if selection.isEmpty {
            // A word does not go on in another line, and no word is that long.
            let line = text.units(ofLine: text.line(at: selection.lowerBound))
            let near = line.clamped(to: max(0, selection.lowerBound - 1000)..<selection.lowerBound + 1000)
            let units = Array(text.units[near])
            guard let word = words.word(at: selection.lowerBound - near.lowerBound, in: units) else {
                self = .none
                return
            }
            looked = near.lowerBound + word.lowerBound..<near.lowerBound + word.upperBound
        }
        let query = NCodeFindQuery(text.string(looked), matchesCase: true, wholeWords: selection.isEmpty)
        guard let find = try NCodeFind(query, words: words) else {
            self = .none
            return
        }
        let (matches, isCut) = try find.all(in: text, most: most, limit: limit)
        guard !isCut else {
            self = .tooMany
            return
        }
        let main = matches.lastIndex { $0.range.lowerBound == looked.lowerBound } ?? 0
        self = matches.isEmpty ? .none : .found(matches.map(\.range), main: main)
    }
}

/// What Replace does: the change, and the match it goes to.
package struct NCodeReplacing: Equatable, Sendable {
    package let change: NCodeChange?
    /// A place in the text before the change.
    package let next: Range<Int>?

    package init(change: NCodeChange?, next: Range<Int>?) {
        self.change = change
        self.next = next
    }
}

extension NCodeFind {
    /// Replace: the selected match gives way, and the next one is selected. When no match is selected it only goes to
    /// the next one (`replaceNext`). Nil when there is none.
    package func replacing(
        _ selection: Range<Int>, in text: NCodeFindText, limit: NCodeFindLimit
    ) throws -> NCodeReplacing? {
        guard let match = try first(from: selection.lowerBound, in: text, limit: limit) else {
            return nil
        }
        guard match.isPrecise else {
            let next = try first(from: match.range.upperBound, in: text, limit: limit)
            return NCodeReplacing(change: nil, next: next?.range)
        }
        guard match.range == selection else {
            return NCodeReplacing(change: nil, next: match.range)
        }
        let next = try first(from: selection.upperBound, in: text, not: selection, limit: limit)?.range
        return NCodeReplacing(
            change: NCodeChange(selection, replacement(for: match, in: text)),
            next: next == selection ? nil : next)
    }

    /// Replace All: every match that is there now.
    package func replacingAll(in text: NCodeFindText, limit: NCodeFindLimit) throws -> [NCodeChange] {
        try all(in: text, limit: limit).matches.filter(\.isPrecise).map {
            NCodeChange($0.range, replacement(for: $0, in: text))
        }
    }

    /// What is put in for a match.
    package func replacement(for match: NCodeMatch, in text: NCodeFindText) -> String {
        template.words(for: match, in: text)
    }
}
