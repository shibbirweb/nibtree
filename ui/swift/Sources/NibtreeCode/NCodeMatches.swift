/// What a code editor marks beside the caret or the selection, `highlightSelectionMatches` of `@codemirror/search`.
public enum NCodeMatching: Sendable {
    /// The same text as the selection.
    case selection
    /// That, and without a selection the word at the caret wherever it stands.
    case word
}

extension NCodeSource {
    /// CodeMirror's `maxMatches`: with more of them in view nothing is marked.
    package static let mostMatches = 100
    /// A longer selection is no word anybody looks for.
    private static let longest = 200
    /// Far more than any word has.
    private static let around = 1000

    /// The places in `range` with the same text, that of a word also around the caret itself.
    package func matches(
        of carets: NCodeCarets, _ matching: NCodeMatching, words: NCodeWords, in range: Range<Int>
    ) -> [Range<Int>] {
        guard carets.isSingle else {
            return []
        }
        let caret = carets.main
        let looked: Range<Int>
        if caret.isEmpty {
            guard matching == .word, let word = word(at: caret.head, words) else {
                return []
            }
            looked = word
        } else {
            looked = caret.range
        }
        let wanted = slice(looked)
        guard let first = wanted.first, caret.isEmpty || wanted.count <= Self.longest else {
            return []
        }
        let range = range.clamped(to: 0..<length)
        // With what is beside it, to see where words end.
        let start = max(0, range.lowerBound - 2)
        let units = slice(start..<range.upperBound + 2)
        var found: [Range<Int>] = []
        var index = range.lowerBound - start
        let last = range.upperBound - start - wanted.count
        while index <= last {
            guard units[index] == first, units[index..<index + wanted.count].elementsEqual(wanted) else {
                index += 1
                continue
            }
            let match = start + index..<start + index + wanted.count
            index += wanted.count
            let counts =
                caret.isEmpty
                ? words.isApart(match.lowerBound - start..<match.upperBound - start, in: units)
                : match.lowerBound >= looked.upperBound || match.upperBound <= looked.lowerBound
            if counts {
                found.append(match)
                if found.count > Self.mostMatches {
                    return []
                }
            }
        }
        return found
    }

    private func word(at place: Int, _ words: NCodeWords) -> Range<Int>? {
        let range = range(ofLine: line(at: place))
        let near = range.clamped(to: max(0, place - Self.around)..<place + Self.around)
        return words.word(at: place - near.lowerBound, in: slice(near)).map {
            near.lowerBound + $0.lowerBound..<near.lowerBound + $0.upperBound
        }
    }
}

extension NCodeWords {
    /// No letter of a word is right beside it.
    func isApart(_ range: Range<Int>, in text: [UInt16]) -> Bool {
        (range.lowerBound == 0 || !isWord(before(range.lowerBound, text).scalar))
            && (range.upperBound == text.count || !isWord(after(range.upperBound, text).scalar))
    }
}
