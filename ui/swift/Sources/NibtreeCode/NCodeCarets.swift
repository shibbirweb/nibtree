/// A caret or a selection of a code editor, in UTF-16 units: `head` is the end that moves.
package struct NCodeCaret: Hashable, Sendable {
    package let anchor: Int
    package let head: Int

    package init(anchor: Int, head: Int) {
        self.anchor = anchor
        self.head = head
    }

    package init(_ place: Int) {
        self.init(anchor: place, head: place)
    }

    /// A selection made from its start to its end.
    package init(_ range: Range<Int>) {
        self.init(anchor: range.lowerBound, head: range.upperBound)
    }

    package var range: Range<Int> { min(anchor, head)..<max(anchor, head) }

    package var isEmpty: Bool { anchor == head }

    /// The same way round over another range.
    package func over(_ range: Range<Int>) -> NCodeCaret {
        head < anchor
            ? NCodeCaret(anchor: range.upperBound, head: range.lowerBound) : NCodeCaret(range)
    }
}

/// All carets of an editor, CodeMirror's `EditorSelection`: in the order of the text, those that touch made one. One of
/// them is the main one, which macOS has as its selection. There is always one.
package struct NCodeCarets: Hashable, Sendable {
    package let all: [NCodeCaret]
    package let mainIndex: Int

    package init(_ caret: NCodeCaret) {
        self.init([caret])
    }

    /// `main` is the index in the list as it is given; an empty list is a caret at the start.
    package init(_ carets: [NCodeCaret], main: Int = 0) {
        let carets = carets.isEmpty ? [NCodeCaret(0)] : carets
        let given = min(max(0, main), carets.count - 1)
        // Two that start at the same place stay as they were given.
        let order = carets.indices.sorted {
            (carets[$0].range.lowerBound, $0) < (carets[$1].range.lowerBound, $1)
        }
        var mainIndex = order.firstIndex(of: given) ?? 0
        var kept: [NCodeCaret] = []
        for index in order {
            let (caret, range) = (carets[index], carets[index].range)
            guard let last = kept.last?.range,
                caret.isEmpty ? range.lowerBound <= last.upperBound : range.lowerBound < last.upperBound
            else {
                kept.append(caret)
                continue
            }
            if kept.count <= mainIndex {
                mainIndex -= 1
            }
            kept[kept.count - 1] = caret.over(last.lowerBound..<max(last.upperBound, range.upperBound))
        }
        all = kept
        self.mainIndex = mainIndex
    }

    package var main: NCodeCaret { all[mainIndex] }

    /// Without the main one.
    package var others: [NCodeCaret] {
        var others = all
        others.remove(at: mainIndex)
        return others
    }

    package var isSingle: Bool { all.count == 1 }

    /// With one more, which is the main one from now on or not.
    package func adding(_ caret: NCodeCaret, isMain: Bool = true) -> NCodeCarets {
        NCodeCarets([caret] + all, main: isMain ? 0 : mainIndex + 1)
    }

    /// Without the one at a place; nil when none is there or it is the only one.
    package func removing(at place: Int) -> NCodeCarets? {
        guard all.count > 1,
            let index = all.firstIndex(where: { $0.range.lowerBound <= place && $0.range.upperBound >= place })
        else {
            return nil
        }
        var left = all
        left.remove(at: index)
        return NCodeCarets(left, main: mainIndex == index ? 0 : mainIndex - (mainIndex > index ? 1 : 0))
    }

    /// No place past the end of a text.
    package func clamped(to length: Int) -> NCodeCarets {
        guard let last = all.last, last.range.upperBound > length else {
            return self
        }
        return NCodeCarets(
            all.map { NCodeCaret(anchor: min($0.anchor, length), head: min($0.head, length)) },
            main: mainIndex)
    }

    /// Where they are after changes. A caret where something was put in stays before it, or with `after` goes behind
    /// it; a selection never takes in what was put at its ends.
    package func moved(by changes: NCodeChanges, after: Bool = false) -> NCodeCarets {
        NCodeCarets(
            all.map { caret in
                guard !caret.isEmpty else {
                    return NCodeCaret(changes.moved(caret.head, after: after))
                }
                let start = changes.moved(caret.range.lowerBound, after: true)
                return caret.over(start..<max(start, changes.moved(caret.range.upperBound)))
            }, main: mainIndex)
    }

    /// The same with both ends behind what was put in there.
    package func pushed(by changes: NCodeChanges) -> NCodeCarets {
        NCodeCarets(
            all.map { caret in
                NCodeCaret(
                    anchor: changes.moved(caret.anchor, after: true), head: changes.moved(caret.head, after: true))
            }, main: mainIndex)
    }

    /// The same words in place of every selection, as a letter does, without a look at the text. `back` units before a
    /// caret go too: a letter that gives way to its accented one.
    package func typed(_ words: String, back: Int = 0) -> NCodeEdit {
        var (changes, next, spot, shift): ([NCodeChange], [NCodeCaret], Int, Int) = ([], [], 0, 0)
        let length = words.utf16.count
        for caret in all {
            let start = max(spot, caret.range.lowerBound - back)
            let range = start..<max(start, caret.range.upperBound)
            changes.append(NCodeChange(range, words))
            next.append(NCodeCaret(start + shift + length))
            shift += length - range.count
            spot = range.upperBound
        }
        return NCodeEdit(NCodeChanges(changes), NCodeCarets(next, main: mainIndex))
    }
}
