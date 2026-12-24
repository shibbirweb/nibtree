import Foundation

/// Writes blocks of a rich document as Markdown, the way ui/web's editor does: `-` lists, `**`, `#` headings and
/// fenced code.
enum NRichWriter {
    /// Each block of the top level, with a blank line between.
    static func write(_ tops: [[NRichBlock]]) -> String {
        var out: [String] = []
        var last: Sibling?
        for top in tops {
            let (lines, sibling) = write(top[...], 0..<top.count, depth: 0, after: last)
            out.append(lines.joined(separator: "\n"))
            last = sibling
        }
        return out.joined(separator: "\n\n")
    }

    /// What the next block has to know: a list right after a list of the same kind takes the other mark, or they would
    /// be one.
    private enum Sibling: Equatable {
        case list(isNumbered: Bool, isOther: Bool)
        case paragraph, other

        var isList: Bool {
            if case .list = self { true } else { false }
        }
    }

    /// The lines of everything in `range` at `depth`.
    private static func write(_ blocks: ArraySlice<NRichBlock>, depth: Int, isTight: Bool) -> [String] {
        var out: [String] = []
        var last: Sibling?
        for group in NRichDocument.groups(blocks, depth: depth) {
            if group.count == 1, blocks.count > 1, blocks[group.lowerBound].isEmptyParagraph,
                blocks[group.lowerBound].path.count == depth {
                continue
            }
            let (lines, sibling) = write(blocks, group, depth: depth, after: last)
            if let last {
                // Words and the list under them stay together in a tight item.
                let isJoined = isTight && last == .paragraph && sibling.isList
                out += isJoined ? [] : [""]
            }
            out += lines
            last = sibling
        }
        return out
    }

    private static func write(
        _ blocks: ArraySlice<NRichBlock>, _ group: Range<Int>, depth: Int, after last: Sibling?
    ) -> (lines: [String], sibling: Sibling) {
        let first = blocks[group.lowerBound]
        guard first.path.count > depth else {
            return (lines(first), first.kind == .paragraph ? .paragraph : .other)
        }
        let inside = blocks[group]
        switch first.path[depth].kind {
        case .quote:
            let lines = write(inside, depth: depth + 1, isTight: false)
            return (lines.map { $0.isEmpty ? ">" : "> " + $0 }, .other)
        case .list(let isNumbered, let start, let isLoose):
            let isOther = last == .list(isNumbered: isNumbered, isOther: false)
            let lines = list(inside, depth: depth, isLoose: isLoose) { number in
                if isNumbered {
                    return "\(start + number)\(isOther ? ")" : ".")"
                }
                return isOther ? "*" : "-"
            }
            return (lines, .list(isNumbered: isNumbered, isOther: isOther))
        case .table(let aligns):
            return (table(inside, aligns, depth: depth), .other)
        case .item, .row, .cell:
            // Only ever inside a list or a table.
            return (write(inside, depth: depth + 1, isTight: false), .other)
        }
    }

    // MARK: Blocks

    private static func lines(_ block: NRichBlock) -> [String] {
        switch block.kind {
        case .paragraph:
            return split(NRichInlineWriter.write(block.text, .paragraph))
        case .heading(let depth):
            let words = NRichInlineWriter.write(block.text, .line)
            return [String(repeating: "#", count: depth) + (words.isEmpty ? "" : " " + words)]
        case .code(let info):
            let code = split(block.text.plain)
            let mark: Character = info.contains("`") ? "~" : "`"
            let longest = code.map { line in line.drop { $0 == " " }.prefix { $0 == mark }.count }.max() ?? 0
            let fence = String(repeating: mark, count: max(3, longest + 1))
            return [fence + info] + (block.text.isEmpty ? [] : code) + [fence]
        case .rule:
            return ["---"]
        case .html(let text):
            return split(text)
        }
    }

    private static func split(_ text: String) -> [String] {
        text.split(separator: "\n", omittingEmptySubsequences: false).map { String($0) }
    }

    private static func list(
        _ blocks: ArraySlice<NRichBlock>, depth: Int, isLoose: Bool, mark: (Int) -> String
    ) -> [String] {
        var out: [String] = []
        for (number, item) in NRichDocument.groups(blocks, depth: depth + 1).enumerated() {
            let sign = mark(number)
            let indent = String(repeating: " ", count: sign.count + 1)
            var box = ""
            if case .item(let isDone?) = blocks[item.lowerBound].path[depth + 1].kind {
                box = isDone ? "[x] " : "[ ] "
            }
            if isLoose, number > 0 {
                out.append("")
            }
            for (row, line) in write(blocks[item], depth: depth + 2, isTight: !isLoose).enumerated() {
                if row == 0 {
                    out.append(line.isEmpty && box.isEmpty ? sign : "\(sign) \(box)\(line)")
                } else {
                    out.append(line.isEmpty ? "" : indent + line)
                }
            }
        }
        return out
    }

    private static func table(_ blocks: ArraySlice<NRichBlock>, _ aligns: [NRichAlign], depth: Int) -> [String] {
        var out: [String] = []
        for (number, row) in NRichDocument.groups(blocks, depth: depth + 1).enumerated() {
            let cells = NRichDocument.groups(blocks[row], depth: depth + 2).map { cell in
                blocks[cell].map { NRichInlineWriter.write($0.text, .cell) }.joined(separator: " ")
            }
            out.append("| " + cells.joined(separator: " | ") + " |")
            if number == 0 {
                let marks = cells.indices.map { column in
                    switch column < aligns.count ? aligns[column] : .natural {
                    case .natural: "---"
                    case .left: ":--"
                    case .center: ":-:"
                    case .right: "--:"
                    }
                }
                out.append("| " + marks.joined(separator: " | ") + " |")
            }
        }
        return out
    }
}
