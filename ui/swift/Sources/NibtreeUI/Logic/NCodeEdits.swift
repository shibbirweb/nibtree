import NibtreeCode

/// One change of a code editor's text: `range` (UTF-16) replaced by `text`, and what is selected after it.
struct NCodeEdit: Equatable, Sendable {
    let range: Range<Int>
    let text: String
    let selection: Range<Int>

    func applied(to source: String) -> String {
        var units = Array(source.utf16)
        units.replaceSubrange(range, with: text.utf16)
        return String(decoding: units, as: UTF16.self)
    }
}

/// The edits of CodeMirror's `defaultKeymap` and `indentWithTab` that a macOS text view does not have. Each is nil when
/// it changes nothing.
struct NCodeEdits {
    private static let tab = UInt16(ascii: "\t")
    private static let pairs: [UInt16: UInt16] = [
        UInt16(ascii: "("): UInt16(ascii: ")"), UInt16(ascii: "["): UInt16(ascii: "]"),
        UInt16(ascii: "{"): UInt16(ascii: "}"),
    ]

    let text: [UInt16]
    let selection: Range<Int>
    let language: NCodeLanguage
    let indent: NCodeIndent

    init(_ text: String, selection: Range<Int>, language: NCodeLanguage, indent: NCodeIndent = NCodeIndent()) {
        self.indent = indent
        self.text = Array(text.utf16)
        self.selection = selection.clamped(to: 0..<self.text.count)
        self.language = language
    }

    // MARK: Lines

    private func lineStart(_ index: Int) -> Int {
        text[..<index].lastIndex(of: .newline).map { $0 + 1 } ?? 0
    }

    private func lineEnd(_ index: Int) -> Int {
        text[index...].firstIndex(of: .newline) ?? text.count
    }

    /// The selected lines, without one that is only touched at its start.
    private var block: Range<Int> {
        let start = lineStart(selection.lowerBound)
        let last = selection.upperBound
        let isTouched = !selection.isEmpty && last > start && lineStart(last) == last
        return start..<lineEnd(isTouched ? last - 1 : last)
    }

    private var lines: [Range<Int>] {
        let block = block
        var lines: [Range<Int>] = []
        var start = block.lowerBound
        while start <= block.upperBound {
            let stop = lineEnd(start)
            lines.append(start..<stop)
            start = stop + 1
        }
        return lines
    }

    private func string(_ range: Range<Int>) -> String { String(decoding: text[range], as: UTF16.self) }

    /// How many units of space a line starts with.
    private func lead(_ line: Range<Int>) -> Int {
        (text[line].firstIndex { $0 != 32 && $0 != Self.tab } ?? line.upperBound) - line.lowerBound
    }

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

    /// Units taken out of a line at `at`, and words put there.
    private struct Change {
        let at: Int
        let cut: Int
        let put: String
    }

    /// The selected lines with a change in each, the selection moving along.
    private func rewrite(_ change: (Range<Int>) -> Change?) -> NCodeEdit? {
        let changes = lines.compactMap(change).filter { $0.cut > 0 || !$0.put.isEmpty }
        if changes.isEmpty {
            return nil
        }
        let block = block
        var (words, spot) = ("", block.lowerBound)
        for change in changes {
            words += string(spot..<change.at) + change.put
            spot = change.at + change.cut
        }
        words += string(spot..<block.upperBound)
        func moved(_ index: Int) -> Int {
            var shift = 0
            for change in changes where index >= change.at {
                let put = change.put.utf16.count
                if index < change.at + change.cut {
                    return change.at + min(index - change.at, put) + shift
                }
                shift += put - change.cut
            }
            return index + shift
        }
        return NCodeEdit(
            range: block, text: words, selection: moved(selection.lowerBound)..<moved(selection.upperBound))
    }

    // MARK: Indentation

    /// Tab.
    func indented() -> NCodeEdit? {
        rewrite { Change(at: $0.lowerBound, cut: 0, put: space(indent.size)) }
    }

    /// Shift+Tab.
    func outdented() -> NCodeEdit? {
        rewrite { line in
            let lead = lead(line)
            let kept = max(0, columns(line) - indent.size)
            let isSpaces = !text[line.lowerBound..<line.lowerBound + lead].contains(Self.tab)
            if lead == 0 {
                return nil
            }
            return isSpaces
                ? Change(at: line.lowerBound + kept, cut: lead - kept, put: "")
                : Change(at: line.lowerBound, cut: lead, put: space(kept))
        }
    }

    /// Return: the next line starts where this one does, or a step deeper after an opening bracket. Between two
    /// brackets the closing one gets a line of its own. `below`: the new line goes under this one (Cmd+Return).
    func newline(below: Bool = false) -> NCodeEdit {
        var (start, stop) = (selection.lowerBound, selection.upperBound)
        let line = lineStart(start)..<lineEnd(start)
        if below {
            stop = lineEnd(stop)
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
        let words = "\n" + lead + (isBetween ? "\n" + space(base) : "")
        let caret = start + 1 + lead.utf16.count
        return NCodeEdit(range: start..<max(start, stop), text: words, selection: caret..<caret)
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

    // MARK: Whole lines

    /// Option+Up and Option+Down.
    func moved(down: Bool) -> NCodeEdit? {
        let block = block
        if down ? block.upperBound == text.count : block.lowerBound == 0 {
            return nil
        }
        if down {
            let next = block.upperBound + 1..<lineEnd(block.upperBound + 1)
            let shift = next.count + 1
            return NCodeEdit(
                range: block.lowerBound..<next.upperBound, text: string(next) + "\n" + string(block),
                selection: selection.lowerBound + shift..<min(text.count, selection.upperBound + shift))
        }
        let last = lineStart(block.lowerBound - 1)..<block.lowerBound - 1
        let shift = last.count + 1
        return NCodeEdit(
            range: last.lowerBound..<block.upperBound, text: string(block) + "\n" + string(last),
            selection: selection.lowerBound - shift..<selection.upperBound - shift)
    }

    /// Shift+Option+Up and Shift+Option+Down.
    func copied(down: Bool) -> NCodeEdit {
        let block = block
        let words = string(block)
        let shift = down ? block.count + 1 : 0
        return NCodeEdit(
            range: block, text: words + "\n" + words,
            selection: selection.lowerBound + shift..<selection.upperBound + shift)
    }

    /// Shift+Cmd+K. The caret stays in its column on the line that comes up.
    func deleted() -> NCodeEdit? {
        if text.isEmpty {
            return nil
        }
        let block = block
        let column = selection.upperBound - lineStart(selection.upperBound)
        if block.upperBound < text.count {
            let next = block.upperBound + 1..<lineEnd(block.upperBound + 1)
            let caret = block.lowerBound + min(column, next.count)
            return NCodeEdit(range: block.lowerBound..<next.lowerBound, text: "", selection: caret..<caret)
        }
        let start = max(0, block.lowerBound - 1)
        return NCodeEdit(range: start..<block.upperBound, text: "", selection: start..<start)
    }

    // MARK: Comments

    /// Cmd+/.
    func commented() -> NCodeEdit? {
        switch language {
        case .ts, .tsx, .js, .rust, .php, .go, .java, .cpp, .kotlin, .csharp, .swift: lineComment("//")
        case .python, .yaml, .ruby, .shell, .toml, .dockerfile: lineComment("#")
        case .sql: lineComment("--")
        case .css: blockComment("/*", "*/")
        case .html, .svelte, .md, .xml: blockComment("<!--", "-->")
        case .json, .plain: nil
        }
    }

    private func has(_ word: String, at index: Int) -> Bool { text[index...].starts(with: word.utf16) }

    /// Takes the comment off the lines when all of them have one, else puts one before each.
    private func lineComment(_ sign: String) -> NCodeEdit? {
        let full = lines.count == 1 ? lines : lines.filter { lead($0) < $0.count }
        if full.isEmpty {
            return nil
        }
        let depth = full.map(lead).min() ?? 0
        let isCommented = full.allSatisfy { has(sign, at: $0.lowerBound + lead($0)) }
        return rewrite { line in
            guard full.contains(line) else {
                return nil
            }
            if isCommented {
                let at = line.lowerBound + lead(line)
                let after = at + sign.utf16.count
                let isSpaced = after < line.upperBound && text[after] == 32
                return Change(at: at, cut: sign.utf16.count + (isSpaced ? 1 : 0), put: "")
            }
            return Change(at: line.lowerBound + depth, cut: 0, put: sign + " ")
        }
    }

    /// Puts the lines in one comment, or takes them out of it.
    private func blockComment(_ open: String, _ close: String) -> NCodeEdit? {
        let block = block
        let start = block.lowerBound + lead(block.lowerBound..<lineEnd(block.lowerBound))
        let words = string(start..<block.upperBound)
        let isCommented = words.hasPrefix(open) && words.hasSuffix(close) && words.count >= open.count + close.count
        var inside = isCommented ? String(words.dropFirst(open.count).dropLast(close.count)) : words
        var shift = open.utf16.count + 1
        if isCommented {
            shift = -open.utf16.count
            if inside.hasPrefix(" ") {
                inside.removeFirst()
                shift -= 1
            }
            if inside.hasSuffix(" ") {
                inside.removeLast()
            }
        } else {
            inside = "\(open) \(words) \(close)"
        }
        let limit = start + inside.utf16.count
        func moved(_ index: Int) -> Int { index < start ? index : min(limit, max(start, index + shift)) }
        return NCodeEdit(
            range: start..<block.upperBound, text: inside,
            selection: moved(selection.lowerBound)..<moved(selection.upperBound))
    }
}
