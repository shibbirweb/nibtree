/// The blocks that hold other blocks: quotes and lists.
extension NMarkdownBlocks {
    func quote(_ start: Int, _ end: Int, silent: Bool) -> Bool {
        guard !isIndented(start), !isEmpty(start), unit(text(start)) == NMarkdownUnit.greater else {
            return false
        }
        if silent {
            return true
        }
        let before = lines
        let (outer, outerEnd, outerIndent) = (parent, lineEnd, blockIndent)
        parent = .blockquote
        var endsEmpty = false
        var row = start
        while row < end, !isEmpty(row) {
            if unit(text(row)) == NMarkdownUnit.greater, lines[row].indent >= blockIndent {
                endsEmpty = hideMark(row)
                row += 1
                continue
            }
            if endsEmpty {
                break
            }
            if endsQuote(row, end) {
                // The quote's own blocks must not read on past it.
                lineEnd = row
                if blockIndent != 0 {
                    lines[row].indent -= blockIndent
                }
                break
            }
            lines[row].indent = -1
            row += 1
        }
        blockIndent = 0
        push(.open, "blockquote", line: start)
        read(from: start, to: row)
        push(.close, "blockquote")
        (parent, lineEnd, blockIndent) = (outer, outerEnd, outerIndent)
        lines = before
        return true
    }

    /// Hides a line's `>` and the space after it. Whether nothing else is on the line.
    private func hideMark(_ row: Int) -> Bool {
        var spot = text(row) + 1
        let (end, indent, offset) = (lines[row].end, lines[row].indent, lines[row].offset)
        var initial = indent + 1
        var spaced = false
        var splitsTab = false
        if spot < end, source[spot] == NMarkdownUnit.space {
            spot += 1
            initial += 1
            spaced = true
        } else if spot < end, source[spot] == NMarkdownUnit.tab {
            spaced = true
            if (offset + initial) % 4 == 3 {
                spot += 1
                initial += 1
            } else {
                // The tab is wider than the one column the mark takes: the rest stays as indent.
                splitsTab = true
            }
        }
        lines[row].start = spot
        var columns = initial
        while spot < end, source[spot].isBlank {
            columns += source[spot] == NMarkdownUnit.tab ? 4 - (columns + offset + (splitsTab ? 1 : 0)) % 4 : 1
            spot += 1
        }
        lines[row].offset = indent + 1 + (spaced ? 1 : 0)
        lines[row].indent = columns - initial
        lines[row].shift = spot - lines[row].start
        return spot >= end
    }

    // MARK: Lists

    /// The end of the `-`, `*` or `+` the line starts with, or nil.
    private func bulletEnd(_ row: Int) -> Int? {
        let start = text(row)
        guard start < lines[row].end,
            [NMarkdownUnit.star, NMarkdownUnit.dash, NMarkdownUnit.plus].contains(source[start])
        else {
            return nil
        }
        return start + 1 == lines[row].end || source[start + 1].isBlank ? start + 1 : nil
    }

    /// The end of the `1.` or `1)` the line starts with, or nil.
    private func numberEnd(_ row: Int) -> Int? {
        let (start, end) = (text(row), lines[row].end)
        var spot = start
        while spot < end, source[spot].isDigit {
            spot += 1
        }
        guard spot > start, spot - start < 10, spot < end,
            source[spot] == NMarkdownUnit.dot || source[spot] == NMarkdownUnit.close
        else {
            return nil
        }
        return spot + 1 == end || source[spot + 1].isBlank ? spot + 1 : nil
    }

    func list(_ start: Int, _ end: Int, silent: Bool) -> Bool {
        let indent = lines[start].indent
        if isIndented(start) || (listIndent >= 0 && indent - listIndent >= 4 && indent < blockIndent) {
            return false
        }
        // Only a list that starts with 1 and has text may interrupt a paragraph.
        let interrupts = silent && parent == .paragraph && indent >= blockIndent
        let number = numberEnd(start)
        guard let first = number ?? bulletEnd(start) else {
            return false
        }
        let value = number.flatMap { Int(string(text(start)..<($0 - 1))) } ?? 1
        if interrupts, value != 1 || skipBlanks(from: first) >= lines[start].end {
            return false
        }
        if silent {
            return true
        }
        let marker = source[first - 1]
        let tag = number == nil ? "ul" : "ol"
        let opened = push(.open, tag, line: start)
        if value != 1 {
            tokens[opened].attributes = [("start", String(value))]
        }
        let outer = parent
        parent = .list
        items(from: start, to: end, first: first, marker: marker, opened: opened) { [self] row in
            number == nil ? bulletEnd(row) : numberEnd(row)
        }
        push(.close, tag)
        parent = outer
        return true
    }

    private func items(
        from start: Int, to end: Int, first: Int, marker: UInt16, opened: Int, markEnd: (Int) -> Int?
    ) {
        var row = start
        var after = first
        var isTight = true
        var endedEmpty = false
        while row < end {
            let stayed = item(row, end, after: after)
            if !stayed || endedEmpty {
                isTight = false
            }
            endedEmpty = line - row > 1 && isEmpty(line - 1)
            row = line
            if row >= end || lines[row].indent < blockIndent || isIndented(row) || endsList(row, end) {
                break
            }
            guard let next = markEnd(row), source[next - 1] == marker else {
                break
            }
            after = next
        }
        line = row
        if isTight {
            hideParagraphs(from: opened)
        }
    }

    /// Reads one item, whose mark ends at `after`. Whether its blocks have no blank lines between them.
    private func item(_ row: Int, _ end: Int, after: Int) -> Bool {
        let before = lines[row]
        let initial = before.indent + after - text(row)
        var columns = initial
        var spot = after
        while spot < before.end, source[spot].isBlank {
            columns += source[spot] == NMarkdownUnit.tab ? 4 - (columns + before.offset) % 4 : 1
            spot += 1
        }
        let isBare = spot >= before.end
        // More than four columns is a space, then indented code.
        let gap = isBare || columns - initial > 4 ? 1 : columns - initial
        let (outerTight, outerList, outerIndent) = (tight, listIndent, blockIndent)
        push(.open, "li", line: row)
        listIndent = blockIndent
        blockIndent = initial + gap
        tight = true
        lines[row].shift = spot - before.start
        lines[row].indent = columns
        if isBare, isEmpty(row + 1) {
            // An item may start with one blank line at most.
            line = min(row + 2, end)
        } else {
            read(from: row, to: end)
        }
        let stayed = tight
        (tight, listIndent, blockIndent) = (outerTight, outerList, outerIndent)
        lines[row] = before
        push(.close, "li")
        return stayed
    }

    /// A tight list's paragraphs are not written, only their words.
    private func hideParagraphs(from opened: Int) {
        let inside = tokens[opened].level + 2
        for index in tokens.indices.dropFirst(opened + 1)
        where tokens[index].level == inside && tokens[index].tag == "p" {
            tokens[index].hidden = true
        }
    }
}
