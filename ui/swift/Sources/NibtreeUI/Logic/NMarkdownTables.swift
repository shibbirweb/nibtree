/// Tables, and the `[name]: address` lines links refer to.
extension NMarkdownBlocks {
    private static let dashes = NPattern("^:?-+:?$")

    func table(_ start: Int, _ end: Int, silent: Bool) -> Bool {
        guard start + 2 <= end, lines[start + 1].indent >= blockIndent, !isIndented(start + 1), !isIndented(start),
            let aligns = aligns(start + 1)
        else {
            return false
        }
        let header = Self.trimmed(lineText(start))
        guard header.utf8.contains(UInt8(ascii: "|")) else {
            return false
        }
        let titles = Self.cells(header)
        if titles.isEmpty || titles.count != aligns.count {
            return false
        }
        if silent {
            return true
        }
        let outer = parent
        parent = .table
        push(.open, "table", line: start)
        push(.open, "thead", line: start)
        tableRow(titles, tag: "th", aligns: aligns, line: start)
        push(.close, "thead")
        var row = start + 2
        while row < end {
            if lines[row].indent < blockIndent || endsQuote(row, end) || isEmpty(row) || isIndented(row) {
                break
            }
            if row == start + 2 {
                push(.open, "tbody", line: row)
            }
            tableRow(Self.cells(Self.trimmed(lineText(row))), tag: "td", aligns: aligns, line: row)
            row += 1
        }
        if row > start + 2 {
            push(.close, "tbody")
        }
        push(.close, "table")
        parent = outer
        line = row
        return true
    }

    /// Each column's alignment from the line under the titles ("" for none), or nil when it is not such a line.
    private func aligns(_ row: Int) -> [String]? {
        let (start, end) = (text(row), lines[row].end)
        guard end - start >= 2 else {
            return nil
        }
        let units = source[start..<end]
        let marks = [NMarkdownUnit.pipe, NMarkdownUnit.dash, NMarkdownUnit.colon]
        guard marks.contains(source[start]), units.allSatisfy({ marks.contains($0) || $0.isBlank }) else {
            return nil
        }
        // "- -" is a list.
        if source[start] == NMarkdownUnit.dash, source[start + 1].isBlank {
            return nil
        }
        let parts = lineText(row).split(separator: "|", omittingEmptySubsequences: false)
        var aligns: [String] = []
        for (index, part) in parts.enumerated() {
            let mark = Self.trimmed(String(part))
            if mark.isEmpty {
                if index == 0 || index == parts.count - 1 {
                    continue
                }
                return nil
            }
            guard Self.dashes.matches(mark) else {
                return nil
            }
            let left = mark.hasPrefix(":")
            aligns.append(mark.hasSuffix(":") ? (left ? "center" : "right") : (left ? "left" : ""))
        }
        return aligns
    }

    /// A row's cells: `|` parts them, `\|` is a bar in a cell.
    static func cells(_ text: String) -> [String] {
        var cells: [[UInt16]] = [[]]
        var isEscaped = false
        for unit in text.utf16 {
            if unit == NMarkdownUnit.pipe {
                if isEscaped {
                    cells[cells.count - 1].removeLast()
                } else {
                    cells.append([])
                    isEscaped = false
                    continue
                }
            }
            isEscaped = unit == NMarkdownUnit.backslash
            cells[cells.count - 1].append(unit)
        }
        if cells.first?.isEmpty ?? false {
            cells.removeFirst()
        }
        if cells.last?.isEmpty ?? false {
            cells.removeLast()
        }
        return cells.map { trimmed(String(decoding: $0, as: UTF16.self)) }
    }

    private func tableRow(_ cells: [String], tag: String, aligns: [String], line: Int) {
        push(.open, "tr", line: line)
        for (index, align) in aligns.enumerated() {
            let opened = push(.open, tag, line: line)
            if !align.isEmpty {
                tokens[opened].attributes = [("style", "text-align:\(align)")]
            }
            push(.inline, line: line, content: index < cells.count ? cells[index] : "")
            push(.close, tag)
        }
        push(.close, "tr")
    }

    // MARK: References

    /// `[name]: address "title"`, which may go on over the next lines.
    func reference(_ start: Int) -> Bool {
        guard !isIndented(start), !isEmpty(start), unit(text(start)) == NMarkdownUnit.bracket else {
            return false
        }
        let units = referenceText(start)
        let end = units.count
        var spot = 1
        while spot < end, units[spot] != NMarkdownUnit.endBracket {
            if units[spot] == NMarkdownUnit.bracket {
                return false
            }
            spot += units[spot] == NMarkdownUnit.backslash ? 2 : 1
        }
        guard spot + 1 < end, units[spot + 1] == NMarkdownUnit.colon else {
            return false
        }
        let name = NMarkdownLinks.label(NMarkdownLinks.string(units, 1..<spot))
        let first = Self.gap(units, from: spot + 2)
        guard !name.isEmpty, let found = NMarkdownLinks.destination(units, from: first, to: end) else {
            return false
        }
        let address = NMarkdownLinks.normalize(found.text)
        guard NMarkdownLinks.isAllowed(address) else {
            return false
        }
        var title = ""
        var last = found.end
        let next = Self.gap(units, from: found.end)
        if next > found.end, let quoted = NMarkdownLinks.title(units, from: next, to: end),
            Self.endsLine(units, quoted.end) {
            title = quoted.text
            last = quoted.end
        }
        guard Self.endsLine(units, last) else {
            return false
        }
        if references[name] == nil {
            references[name] = Reference(address: address, title: title)
        }
        push(.reference, line: start)
        line = start + 1 + units[..<last].filter { $0 == .newline }.count
        return true
    }

    /// The paragraph a reference is in, each line without its indent.
    private func referenceText(_ start: Int) -> [UInt16] {
        let outer = parent
        parent = .reference
        defer { parent = outer }
        var units = Array(source[text(start)..<lines[start].end])
        var row = start + 1
        while row < lineEnd, !isEmpty(row) {
            if lines[row].indent - blockIndent <= 3, lines[row].indent >= 0, endsParagraph(row, lineEnd) {
                break
            }
            units.append(.newline)
            units.append(contentsOf: source[text(row)..<lines[row].end])
            row += 1
        }
        return units
    }

    private static func gap(_ units: [UInt16], from start: Int) -> Int {
        var spot = start
        while spot < units.count, units[spot].isBlank || units[spot] == .newline {
            spot += 1
        }
        return spot
    }

    /// Whether only blanks are left on the line.
    private static func endsLine(_ units: [UInt16], _ start: Int) -> Bool {
        var spot = start
        while spot < units.count, units[spot].isBlank {
            spot += 1
        }
        return spot >= units.count || units[spot] == .newline
    }
}
