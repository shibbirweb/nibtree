/// Python and YAML fold what is indented below a line.
extension NCodeFoldReader {
    /// How far the code of a line is in; nil for a blank line and one with a comment only.
    private func indent(_ line: Int) -> Int? {
        guard let columns = source.leadColumns(ofLine: line, tabSize: tabSize) else {
            return nil
        }
        let start = source.starts[line] + source.lead(ofLine: line).count
        return source.tone(start) == .comment ? nil : columns
    }

    // MARK: Python

    /// Behind the `:` that ends a line, when its body is below. `line` was read just now.
    func startOfBody(_ line: Int) -> Int? {
        // In brackets a line may end like that too.
        guard blocks.open.isEmpty else {
            return nil
        }
        let range = source.range(ofLine: line)
        let (units, tones) = (source.slice(range), source.tones(in: range))
        guard let last = units.indices.last(where: { !units[$0].isSpace && tones[$0] != .comment }),
            units[last] == 58, tones[last] != .string, let own = indent(line)
        else {
            return nil
        }
        for next in line + 1..<max(line + 1, source.starts.count) {
            if let columns = indent(next) {
                return columns > own ? range.lowerBound + last + 1 : nil
            }
        }
        return nil
    }

    /// The last line with code of the body. A line within brackets or a long text may stand anywhere.
    func endOfBody(_ line: Int) -> Int? {
        guard let own = indent(line) else {
            return nil
        }
        var (last, open): (Int?, NCodeBlocks) = (nil, blocks)
        for next in line + 1..<max(line + 1, source.starts.count) {
            let isInside = !open.open.isEmpty
            if !isInside, let columns = indent(next), columns <= own {
                break
            }
            if isInside || indent(next) != nil {
                last = next
            }
            open.walk(next..<next + 1, of: source, language)
        }
        return last
    }

    // MARK: YAML

    /// The last line below that belongs to a line, or with `isFirstOnly` any.
    func endOfYAML(_ line: Int, isFirstOnly: Bool) -> Int? {
        guard let own = indent(line), !isMark(line), !isText(line) else {
            return nil
        }
        let isItem = isItem(line)
        var last: Int?
        for next in line + 1..<max(line + 1, source.starts.count) {
            guard let columns = indent(next) else {
                continue
            }
            // A list may stand right under its key.
            guard columns > own || (columns == own && !isItem && self.isItem(next)), !isMark(next) else {
                break
            }
            last = next
            if isFirstOnly {
                break
            }
        }
        return last
    }

    /// All of it is text, as in a block below `|`.
    private func isText(_ line: Int) -> Bool {
        let range = source.range(ofLine: line)
        return zip(source.slice(range), source.tones(in: range)).allSatisfy { $0.isSpace || $1 == .string }
    }

    private func isItem(_ line: Int) -> Bool {
        let start = source.starts[line] + source.lead(ofLine: line).count
        let sign = source.slice(start..<start + 2)
        return sign.first == 45 && (sign.count == 1 || sign[1].isSpace)
    }

    /// `---` and `...` end a document.
    private func isMark(_ line: Int) -> Bool {
        let start = source.starts[line]
        let sign = source.slice(start..<start + 3)
        return sign == [45, 45, 45] || sign == [46, 46, 46]
    }
}
