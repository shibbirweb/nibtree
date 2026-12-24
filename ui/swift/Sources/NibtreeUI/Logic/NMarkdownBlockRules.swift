/// The blocks that hold no other blocks: code, rules, headings, raw HTML and paragraphs.
extension NMarkdownBlocks {
    func code(_ start: Int, _ end: Int) -> Bool {
        guard isIndented(start) else {
            return false
        }
        var row = start + 1
        var last = row
        while row < end {
            if !isEmpty(row) {
                guard isIndented(row) else {
                    break
                }
                last = row + 1
            }
            row += 1
        }
        line = last
        let text = string(start..<last, indent: 4 + blockIndent, lastBreak: false)
        push(.codeBlock, "code", line: start, content: text + "\n")
        return true
    }

    func fence(_ start: Int, _ end: Int, silent: Bool) -> Bool {
        let open = text(start)
        let marker = unit(open)
        let stop = lines[start].end
        guard !isIndented(start), open + 3 <= stop,
            marker == NMarkdownUnit.tilde || marker == NMarkdownUnit.backtick
        else {
            return false
        }
        let after = skip(marker, from: open)
        let length = after - open
        if length < 3 || (marker == NMarkdownUnit.backtick && source[after..<max(after, stop)].contains(marker)) {
            return false
        }
        if silent {
            return true
        }
        var row = start
        var closed = false
        while true {
            row += 1
            if row >= end {
                break
            }
            let first = text(row)
            let rowEnd = lines[row].end
            if first < rowEnd, lines[row].indent < blockIndent {
                // A line outside the list item or quote ends it.
                break
            }
            if unit(first) != marker || isIndented(row) {
                continue
            }
            let last = skip(marker, from: first)
            if last - first >= length, skipBlanks(from: last) >= rowEnd {
                closed = true
                break
            }
        }
        line = closed ? row + 1 : row
        let content = string((start + 1)..<max(start + 1, row), indent: lines[start].indent, lastBreak: true)
        let index = push(.fence, "code", line: start, content: content)
        tokens[index].info = string(after..<max(after, stop))
        return true
    }

    /// `---`, `* * *` or `___`.
    func rule(_ row: Int, silent: Bool) -> Bool {
        let start = text(row)
        let marker = unit(start)
        guard !isIndented(row), start < lines[row].end,
            [NMarkdownUnit.star, NMarkdownUnit.dash, NMarkdownUnit.underscore].contains(marker)
        else {
            return false
        }
        let marks = source[start..<lines[row].end].filter { !$0.isBlank }
        guard marks.count >= 3, marks.allSatisfy({ $0 == marker }) else {
            return false
        }
        if !silent {
            line = row + 1
            push(.html, line: row, content: "<hr>\n")
        }
        return true
    }

    func heading(_ row: Int, silent: Bool) -> Bool {
        let start = text(row)
        var end = lines[row].end
        guard !isIndented(row), start < end, unit(start) == NMarkdownUnit.hash else {
            return false
        }
        let after = min(end, skip(NMarkdownUnit.hash, from: start))
        let depth = after - start
        guard depth <= 6, after == end || unit(after).isBlank else {
            return false
        }
        if silent {
            return true
        }
        while end > after, source[end - 1].isBlank {
            end -= 1
        }
        var closing = end
        while closing > after, source[closing - 1] == NMarkdownUnit.hash {
            closing -= 1
        }
        if closing > after, source[closing - 1].isBlank {
            end = closing
        }
        line = row + 1
        push("h\(depth)", line: row, inline: Self.trimmed(string(after..<end)))
        return true
    }

    /// Text over a line of `===` or `---`.
    func underlinedHeading(_ start: Int, _ end: Int) -> Bool {
        if isIndented(start) {
            return false
        }
        let outer = parent
        parent = .paragraph
        defer { parent = outer }
        var depth = 0
        var row = start + 1
        while row < end, !isEmpty(row) {
            let indent = lines[row].indent - blockIndent
            if indent <= 3 {
                let marker = unit(text(row))
                if indent >= 0, marker == NMarkdownUnit.dash || marker == NMarkdownUnit.equals,
                    skipBlanks(from: skip(marker, from: text(row))) >= lines[row].end {
                    depth = marker == NMarkdownUnit.equals ? 1 : 2
                    break
                }
                if lines[row].indent >= 0, endsParagraph(row, end) {
                    break
                }
            }
            row += 1
        }
        if depth == 0 {
            return false
        }
        let content = Self.trimmed(string(start..<row, indent: blockIndent, lastBreak: false))
        line = row + 1
        push("h\(depth)", line: start, inline: content)
        return true
    }

    func paragraph(_ start: Int, _ end: Int) {
        let outer = parent
        parent = .paragraph
        defer { parent = outer }
        var row = start + 1
        while row < end, !isEmpty(row) {
            // A line indented further, or a quote's without its mark, always goes on the paragraph.
            if lines[row].indent - blockIndent <= 3, lines[row].indent >= 0, endsParagraph(row, end) {
                break
            }
            row += 1
        }
        let content = Self.trimmed(string(start..<row, indent: blockIndent, lastBreak: false))
        line = row
        push("p", line: start, inline: content)
    }

    // MARK: HTML

    private struct Markup {
        let start: NPattern
        /// The line that ends it; nil for a blank line.
        let end: NPattern?
        var interrupts = true
    }

    private static let blockTags =
        "address|article|aside|base|basefont|blockquote|body|caption|center|col|colgroup|dd|details|dialog|dir|div|dl"
        + "|dt|fieldset|figcaption|figure|footer|form|frame|frameset|h1|h2|h3|h4|h5|h6|head|header|hr|html|iframe"
        + "|legend|li|link|main|menu|menuitem|nav|noframes|ol|optgroup|option|p|param|search|section|summary|table"
        + "|tbody|td|tfoot|th|thead|title|tr|track|ul"

    static let openTag =
        "<[a-z][a-z0-9\\-]*(?:\\s+[a-z_:][a-z0-9:._-]*(?:\\s*=\\s*(?:[^\"'=<>`\\x00-\\x20]+|'[^']*'|\"[^\"]*\"))?)*"
        + "\\s*/?>"
    static let closeTag = "</[a-z][a-z0-9\\-]*\\s*>"

    private static let markups = [
        Markup(
            start: NPattern("^<(script|pre|style|textarea)(?=(\\s|>|$))"),
            end: NPattern("</(script|pre|style|textarea)>")),
        Markup(start: NPattern("^<!--"), end: NPattern("-->")),
        Markup(start: NPattern("^<\\?"), end: NPattern("\\?>")),
        Markup(start: NPattern("^<![a-z]"), end: NPattern(">")),
        Markup(start: NPattern("^<!\\[CDATA\\["), end: NPattern("\\]\\]>")),
        Markup(start: NPattern("^</?(\(blockTags))(?=(\\s|/?>|$))"), end: nil),
        Markup(start: NPattern("^(?:\(openTag)|\(closeTag))\\s*$"), end: nil, interrupts: false),
    ]

    func html(_ start: Int, _ end: Int, silent: Bool) -> Bool {
        guard !isIndented(start), unit(text(start)) == NMarkdownUnit.less, !isEmpty(start) else {
            return false
        }
        let first = lineText(start)
        guard let markup = Self.markups.first(where: { $0.start.matches(first) }) else {
            return false
        }
        if silent {
            return markup.interrupts
        }
        var row = start + 1
        if !(markup.end?.matches(first) ?? false) {
            while row < end {
                if lines[row].indent < blockIndent, markup.end == nil || !isEmpty(row) {
                    break
                }
                if let last = markup.end {
                    if last.matches(lineText(row)) {
                        row += 1
                        break
                    }
                } else if isEmpty(row) {
                    break
                }
                row += 1
            }
        }
        line = row
        push(.html, line: start, content: string(start..<row, indent: blockIndent, lastBreak: true))
        return true
    }
}
