/// Comments (`toggleComment` and `toggleBlockComment` of `@codemirror/commands`).
extension NCodeEdits {
    private struct Signs {
        var line: String?
        var block: (open: String, close: String)?
    }

    /// `commentTokens` of the language's data.
    private var signs: Signs {
        switch language {
        case .ts, .tsx, .js, .rust, .php, .go, .java, .cpp, .kotlin, .csharp, .swift:
            Signs(line: "//", block: ("/*", "*/"))
        case .python, .yaml, .ruby, .shell, .toml, .dockerfile: Signs(line: "#")
        case .sql: Signs(line: "--", block: ("/*", "*/"))
        case .css: Signs(block: ("/*", "*/"))
        case .html, .svelte, .md, .xml: Signs(block: ("<!--", "-->"))
        case .json, .plain: Signs()
        }
    }

    /// Cmd+/: line comments, or the lines in one comment where a language has no others.
    package func commented() -> NCodeEdit? {
        if let sign = signs.line {
            return lineComment(sign)
        }
        return signs.block.flatMap { blockComment($0.open, $0.close, around: wholeLines) }
    }

    /// Option+Cmd+/: the selection in a comment, or out of it.
    package func blockCommented() -> NCodeEdit? {
        signs.block.flatMap { blockComment($0.open, $0.close, around: carets.all.map(\.range)) }
    }

    private func has(_ word: String, at place: Int) -> Bool { text[place...].starts(with: word.utf16) }

    private struct Line {
        let units: Range<Int>
        /// Where its comment would start.
        var place: Int
        let isCommented: Bool
        let isBlank: Bool
        var isSingle = false
    }

    /// Takes the comments off when all lines have one, else puts one before each, as deep as the least deep of them.
    private func lineComment(_ sign: String) -> NCodeEdit? {
        var lines: [Line] = []
        var last = -1
        for caret in carets.all {
            let first = lines.count
            for index in self.lines(of: caret) where index > last {
                last = index
                let units = units(of: index)
                let place = units.lowerBound + lead(units)
                lines.append(
                    Line(units: units, place: place, isCommented: has(sign, at: place),
                        isBlank: place == units.upperBound))
            }
            let own = first..<lines.count
            let depth = own.filter { !lines[$0].isBlank }.map { lines[$0].place - lines[$0].units.lowerBound }.min()
            for index in own where !lines[index].isBlank {
                lines[index].place = lines[index].units.lowerBound + (depth ?? 0)
            }
            if own.count == 1 {
                lines[first].isSingle = true
            }
        }
        if lines.contains(where: { !$0.isCommented && (!$0.isBlank || $0.isSingle) }) {
            let changes = lines.filter { $0.isSingle || !$0.isBlank }.map { NCodeChange(at: $0.place, sign + " ") }
            return edit(changes, carets.moved(by: NCodeChanges(changes), after: true))
        }
        let changes = lines.filter(\.isCommented).map { line in
            let start = line.units.lowerBound + lead(line.units)
            let end = start + sign.utf16.count
            return NCodeChange(start..<(end < text.count && text[end] == 32 ? end + 1 : end), "")
        }
        return edit(changes, carets.moved(by: NCodeChanges(changes)))
    }

    /// The lines of the carets from their first letter on, each once.
    private var wholeLines: [Range<Int>] {
        var ranges: [Range<Int>] = []
        for caret in carets.all {
            let lines = lines(of: caret)
            let first = units(of: lines.lowerBound)
            let end = units(of: lines.upperBound).upperBound
            if let last = ranges.last, last.upperBound > first.lowerBound {
                ranges[ranges.count - 1] = last.lowerBound..<max(last.upperBound, end)
            } else {
                ranges.append(first.lowerBound + lead(first)..<end)
            }
        }
        return ranges
    }

    /// Comments what is not in one yet; when all ranges are in one, takes it off.
    private func blockComment(_ open: String, _ close: String, around ranges: [Range<Int>]) -> NCodeEdit? {
        let found = ranges.map { comment(open, close, around: $0) }
        var changes: [NCodeChange] = []
        for (range, comment) in zip(ranges, found) {
            if let comment, !found.contains(where: { $0 == nil }) {
                changes += [NCodeChange(comment.open, ""), NCodeChange(comment.close, "")]
            } else if comment == nil {
                changes.append(NCodeChange(at: range.lowerBound, open + " "))
                changes.append(NCodeChange(at: range.upperBound, " " + close))
            }
        }
        // Two carets in one comment take it off once.
        var end = 0
        changes = changes.sorted { $0.range.lowerBound < $1.range.lowerBound }.filter { change in
            guard change.range.lowerBound >= end else {
                return false
            }
            end = change.range.upperBound
            return true
        }
        return edit(changes, carets.moved(by: NCodeChanges(changes)))
    }

    /// The signs of a comment just around a range or just inside it, with the space next to them.
    private func comment(
        _ open: String, _ close: String, around range: Range<Int>
    ) -> (open: Range<Int>, close: Range<Int>)? {
        let margin = 50
        let (openCount, closeCount) = (open.utf16.count, close.utf16.count)
        var (before, after) = (range.lowerBound, range.upperBound)
        while before > max(0, range.lowerBound - margin), text[before - 1].isSpace {
            before -= 1
        }
        while after < min(text.count, range.upperBound + margin), text[after].isSpace {
            after += 1
        }
        if before >= openCount, has(open, at: before - openCount), has(close, at: after) {
            return (
                before - openCount..<min(range.lowerBound, before + 1),
                max(range.upperBound, after - 1)..<after + closeCount
            )
        }
        var (start, stop) = (range.lowerBound, range.upperBound)
        while start < stop, text[start].isSpace {
            start += 1
        }
        while stop > start, text[stop - 1].isSpace {
            stop -= 1
        }
        guard stop - start >= openCount + closeCount, has(open, at: start), has(close, at: stop - closeCount) else {
            return nil
        }
        let (inner, outer) = (start + openCount, stop - closeCount)
        let isOpenSpaced = inner < outer && text[inner].isSpace
        let isCloseSpaced = outer - 1 > (isOpenSpaced ? inner : inner - 1) && text[outer - 1].isSpace
        return (start..<inner + (isOpenSpaced ? 1 : 0), outer - (isCloseSpaced ? 1 : 0)..<stop)
    }
}
