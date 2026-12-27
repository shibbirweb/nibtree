/// What one caret does when something is typed. Places are of the text before any caret changed it, but for the
/// caret's own changes.
struct NCodeStroke {
    var changes: [NCodeChange]
    var caret: NCodeCaret
    /// Where a closing bracket is that nobody typed.
    var closed: Int?

    /// Words in place of a selection.
    init(_ words: String, over range: Range<Int>) {
        changes = [NCodeChange(range, words)]
        caret = NCodeCaret(range.lowerBound + words.utf16.count)
    }

    init(_ changes: [NCodeChange], caret: NCodeCaret, closed: Int? = nil) {
        self.changes = changes
        self.caret = caret
        self.closed = closed
    }

    mutating func move(by shift: Int) {
        caret = NCodeCaret(anchor: caret.anchor + shift, head: caret.head + shift)
        closed = closed.map { $0 + shift }
    }
}

/// What the editor makes of something typed: brackets that close by themselves, and a line that takes its right
/// indentation. One edit, at all carets.
package struct NCodeTyped: Equatable, Sendable {
    package let edit: NCodeEdit
    /// Where closing brackets are, after it, that nobody typed.
    package let closed: [Int]

    init(_ strokes: [NCodeStroke], main: Int) {
        var (changes, carets, closed, shift): ([NCodeChange], [NCodeCaret], [Int], Int) = ([], [], [], 0)
        for var stroke in strokes {
            stroke.move(by: shift)
            carets.append(stroke.caret)
            closed += stroke.closed.map { [$0] } ?? []
            changes += stroke.changes
            shift += stroke.changes.reduce(0) { $0 + $1.text.utf16.count - $1.range.count }
        }
        edit = NCodeEdit(NCodeChanges(changes), NCodeCarets(carets, main: main))
        self.closed = closed
    }

    /// Where such brackets are after swaps. One that went away, or gave way to a typed one, is one no more.
    package static func moved(_ closed: [Int], by swaps: [NCodeSwap]) -> [Int] {
        swaps.reduce(closed) { closed, swap in
            let (old, new) = (swap.old.utf16.count, swap.new.utf16.count)
            return closed.compactMap { place in
                if place < swap.place {
                    return place
                }
                return place < swap.place + old ? nil : place + new - old
            }
        }
    }
}

/// Which of it the editor does. Each follows a setting of the app.
package struct NCodeTypingRules: Hashable, Sendable {
    package var closesBrackets: Bool
    package var indents: Bool

    package init(closesBrackets: Bool, indents: Bool) {
        self.closesBrackets = closesBrackets
        self.indents = indents
    }
}

extension NCodeSource {
    /// Nil when the letter is only a letter. `closed` are the places of closing brackets that nobody typed.
    package func typed(
        _ letter: String, at carets: NCodeCarets, in language: NCodeLanguage, indent: NCodeIndent,
        closed: [Int] = [], rules: NCodeTypingRules
    ) -> NCodeTyped? {
        guard letter.unicodeScalars.count == 1, let sign = letter.utf16.first else {
            return nil
        }
        // Most letters end here, without a look at more than their line.
        let mayClose = rules.closesBrackets && NCodeClosing.mayMatter(sign)
        guard mayClose || (rules.indents && NCodeOutdent.mayMatter(letter, at: carets.main, in: self)) else {
            return nil
        }
        let language = language.inside(self, at: carets.main.head)
        let closing = mayClose
            ? NCodeClosing(source: self, language: language, closed: closed).strokes(sign, at: carets) : nil
        let strokes = closing ?? carets.all.map { NCodeStroke(letter, over: $0.range) }
        let outdent = NCodeOutdent(source: self, language: language, indent: indent)
        let indented = rules.indents ? outdent.indented(strokes, letter, at: carets) : nil
        return (indented ?? closing).map { NCodeTyped($0, main: carets.mainIndex) }
    }

    /// Backspace between two brackets takes both, when every caret is between two.
    package func pairDeleted(at carets: NCodeCarets, in language: NCodeLanguage) -> NCodeEdit? {
        let language = language.inside(self, at: carets.main.head)
        let strokes = NCodeClosing(source: self, language: language, closed: []).deletion(at: carets)
        return strokes.map { NCodeTyped($0, main: carets.mainIndex).edit }
    }
}

extension NCodeLanguage {
    /// The language at a place: a page has scripts and styles in it.
    func inside(_ source: NCodeSource, at place: Int) -> NCodeLanguage {
        guard self == .html || self == .svelte else {
            return self
        }
        var stop = place
        while stop > 0 {
            let start = max(0, stop - 4000)
            // Some more, for a tag over the edge of two pieces.
            let words = String(decoding: source.slice(start..<min(place, stop + 10)), as: UTF16.self).lowercased()
            let found = [("<script", NCodeLanguage.js), ("</script", self), ("<style", .css), ("</style", self)]
                .compactMap { tag, language in Self.last(tag, in: words).map { (place: $0, language: language) } }
                .max { $0.place < $1.place }
            if let found {
                // Behind the end of its tag.
                let rest = words.utf8.dropFirst(found.place)
                return found.language == self || rest.contains(UInt8(ascii: ">")) || stop < place
                    ? found.language : self
            }
            stop = start
        }
        return self
    }

    /// The last place of a word, in UTF-8.
    private static func last(_ word: String, in words: String) -> Int? {
        let (units, sought) = (Array(words.utf8), Array(word.utf8))
        guard units.count >= sought.count else {
            return nil
        }
        return (0...units.count - sought.count).last { units[$0] == sought[0] && units[$0...].starts(with: sought) }
    }
}
