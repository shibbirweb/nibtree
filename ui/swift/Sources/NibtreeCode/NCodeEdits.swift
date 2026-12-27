/// The commands of a code editor that a macOS text view does not have, at all of its carets: those of CodeMirror's
/// `defaultKeymap` and `indentWithTab`, and those of the Code menu. Each is nil when it changes nothing. They look at a
/// copy of the text, which is fine for a command and too slow for each letter.
package struct NCodeEdits: Sendable {
    static let tab = UInt16(ascii: "\t")
    private static let pairs: [UInt16: UInt16] = [
        UInt16(ascii: "("): UInt16(ascii: ")"), UInt16(ascii: "["): UInt16(ascii: "]"),
        UInt16(ascii: "{"): UInt16(ascii: "}"),
    ]

    package let text: [UInt16]
    /// Where each line starts.
    let starts: [Int]
    package let carets: NCodeCarets
    let language: NCodeLanguage
    let indent: NCodeIndent

    /// `starts` may be left out by who does not have them.
    package init(
        _ text: String, carets: NCodeCarets, language: NCodeLanguage, indent: NCodeIndent = NCodeIndent(),
        starts: [Int]? = nil
    ) {
        self.text = Array(text.utf16)
        self.starts = starts ?? NCodeStarts.all(in: self.text)
        self.carets = carets.clamped(to: self.text.count)
        self.language = language
        self.indent = indent
    }

    // MARK: Lines

    /// The index of the line that has a place.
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

    /// The units of a line without its end.
    func units(of line: Int) -> Range<Int> {
        starts[line]..<(line + 1 < starts.count ? starts[line + 1] - 1 : text.count)
    }

    func string(_ range: Range<Int>) -> String { String(decoding: text[range], as: UTF16.self) }

    /// The lines of a caret, without one that a selection only touches at its start.
    func lines(of caret: NCodeCaret) -> ClosedRange<Int> {
        let first = line(at: caret.range.lowerBound)
        let last = line(at: caret.range.upperBound)
        return first...(last > first && starts[last] == caret.range.upperBound ? last - 1 : last)
    }

    /// The lines of all carets, each once.
    private var touched: [Int] {
        var touched: [Int] = []
        for caret in carets.all {
            touched += lines(of: caret).filter { $0 > touched.last ?? -1 }
        }
        return touched
    }

    /// Lines of carets that follow each other, and which carets are in them (`selectedLineBlocks`).
    var blocks: [(lines: ClosedRange<Int>, carets: Range<Int>)] {
        var blocks: [(lines: ClosedRange<Int>, carets: Range<Int>)] = []
        for (index, caret) in carets.all.enumerated() {
            let lines = lines(of: caret)
            if let last = blocks.last, lines.lowerBound <= last.lines.upperBound + 1 {
                let end = max(last.lines.upperBound, lines.upperBound)
                blocks[blocks.count - 1] = (last.lines.lowerBound...end, last.carets.lowerBound..<index + 1)
            } else {
                blocks.append((lines, index..<index + 1))
            }
        }
        return blocks
    }

    /// The units of a block without the end of its last line.
    func units(of lines: ClosedRange<Int>) -> Range<Int> {
        starts[lines.lowerBound]..<units(of: lines.upperBound).upperBound
    }

    /// How many units of space a line starts with.
    func lead(_ line: Range<Int>) -> Int {
        (text[line].firstIndex { !$0.isSpace } ?? line.upperBound) - line.lowerBound
    }

    // MARK: Changes at each caret

    /// What one caret does: units that give way, and where it is then, in what was put in.
    struct Put {
        let range: Range<Int>
        let text: String
        /// Nil: behind it.
        var caret: NCodeCaret?
    }

    /// The changes of all carets, CodeMirror's `changeByRange`. A caret without one stays on its text. Units that the
    /// caret before took already are not taken twice.
    func each(_ make: (NCodeCaret) -> Put?) -> NCodeEdit? {
        var (changes, next, spot, shift): ([NCodeChange], [NCodeCaret], Int, Int) = ([], [], 0, 0)
        for caret in carets.all {
            guard let put = make(caret) else {
                next.append(NCodeCaret(anchor: caret.anchor + shift, head: caret.head + shift))
                continue
            }
            let start = max(spot, put.range.lowerBound)
            let range = start..<max(start, put.range.upperBound)
            let length = put.text.utf16.count
            let place = put.caret ?? NCodeCaret(length)
            next.append(NCodeCaret(anchor: start + shift + place.anchor, head: start + shift + place.head))
            changes.append(NCodeChange(range, put.text))
            shift += length - range.count
            spot = range.upperBound
        }
        return edit(changes, NCodeCarets(next, main: carets.mainIndex))
    }

    func edit(_ changes: [NCodeChange], _ carets: NCodeCarets) -> NCodeEdit? {
        let changes = NCodeChanges(changes)
        return changes.isEmpty ? nil : NCodeEdit(changes, carets)
    }

    // MARK: Indentation

    /// How many columns a line's leading space takes.
    private func columns(_ line: Range<Int>) -> Int {
        text[line.lowerBound..<line.lowerBound + lead(line)].reduce(0) { column, unit in
            unit == Self.tab ? column + indent.tabSize - column % indent.tabSize : column + 1
        }
    }

    /// The space before a line that begins at a column.
    private func space(_ columns: Int) -> String {
        guard indent.usesTabs else {
            return String(repeating: " ", count: columns)
        }
        return String(repeating: "\t", count: columns / indent.tabSize)
            + String(repeating: " ", count: columns % indent.tabSize)
    }

    /// Tab.
    package func indented() -> NCodeEdit? {
        let changes = touched.map { NCodeChange(at: starts[$0], space(indent.size)) }
        return edit(changes, carets.pushed(by: NCodeChanges(changes)))
    }

    /// Shift+Tab. What stays of the space is not touched.
    package func outdented() -> NCodeEdit? {
        let changes = touched.compactMap { index -> NCodeChange? in
            let line = units(of: index)
            let lead = text[line.lowerBound..<line.lowerBound + lead(line)]
            if lead.isEmpty {
                return nil
            }
            let wanted = Array(space(max(0, columns(line) - indent.size)).utf16)
            let kept = zip(lead, wanted).prefix { $0 == $1 }.count
            return NCodeChange(
                lead.startIndex + kept..<lead.endIndex, String(decoding: wanted[kept...], as: UTF16.self))
        }
        return edit(changes, carets.pushed(by: NCodeChanges(changes)))
    }

    /// Return: the next line starts where this one does, or a step deeper after an opening bracket. Between two
    /// brackets the closing one gets a line of its own. `below`: the new line goes under this one (Cmd+Return).
    package func newline(below: Bool = false) -> NCodeEdit? {
        each { newline(at: $0.range, below: below) }
    }

    private func newline(at selection: Range<Int>, below: Bool) -> Put {
        var (start, stop) = (selection.lowerBound, selection.upperBound)
        let line = units(of: line(at: start))
        if below {
            stop = units(of: self.line(at: stop)).upperBound
            start = stop
        }
        let isBetween = !below && selection.isEmpty && start > 0 && start < text.count
            && Self.pairs[text[start - 1]] == text[start]
        let base = columns(line)
        let isDeeper = isBetween || opens(line.lowerBound..<max(line.lowerBound, min(start, line.upperBound)))
        let lead = space(base + (isDeeper ? indent.size : 0))
        while !isBetween, stop < text.count, text[stop] == 32 || text[stop] == Self.tab {
            stop += 1
        }
        if !isBetween, start > line.lowerBound, start <= line.lowerBound + self.lead(line) {
            // Nothing but space before the caret: the line is left empty.
            start = line.lowerBound
        }
        return Put(
            range: start..<max(start, stop), text: "\n" + lead + (isBetween ? "\n" + space(base) : ""),
            caret: NCodeCaret(1 + lead.utf16.count))
    }

    /// Whether a line's words up to the caret leave a bracket open at their end, or a Python block.
    private func opens(_ words: Range<Int>) -> Bool {
        guard language != .plain, language != .md,
            let last = text[words].last(where: { $0 != 32 && $0 != Self.tab })
        else {
            return false
        }
        return Self.pairs[last] != nil || (language == .python && last == UInt16(ascii: ":"))
    }
}
