import Foundation

/// Cuts Markdown into blocks: a port of markdown-it's block parser (CommonMark and tables), which the web uses. Each
/// line keeps where its text starts, so a quote or a list item reads its lines with its own marks and indent hidden.
/// The rules are in the extensions, in NMarkdownBlockRules, NMarkdownLists and NMarkdownTables.
final class NMarkdownBlocks {
    enum Parent {
        case root, paragraph, reference, blockquote, list, table
    }

    /// One line of the source.
    struct Line {
        /// Where it starts (after a quote's marks) and ends, without its newline.
        var start: Int
        let end: Int
        /// The spaces and tabs before its text, in units and in columns (a tab goes to the next stop of 4). Columns
        /// below zero mark a quote's line without its mark, which can only go on a paragraph.
        var shift: Int
        var indent: Int
        /// The columns a quote's marks took.
        var offset = 0
    }

    struct Reference {
        let address: String
        let title: String
    }

    private static let deepest = 100

    let source: [UInt16]
    var lines: [Line] = []
    var tokens: [NMarkdownToken] = []
    var references: [String: Reference] = [:]
    var blockIndent = 0
    var listIndent = -1
    /// The next line to read, and the end of the lines that may be read.
    var line = 0
    var lineEnd = 0
    var tight = false
    var level = 0
    var parent = Parent.root

    init(_ text: String) {
        let clean = text.replacingOccurrences(of: "\r\n", with: "\n").replacingOccurrences(of: "\r", with: "\n")
            .replacingOccurrences(of: "\0", with: "\u{FFFD}")
        source = Array(clean.utf16)
        var start = 0
        while start < source.count {
            var end = start
            while end < source.count, source[end] != .newline {
                end += 1
            }
            var (spot, indent) = (start, 0)
            while spot < end, source[spot].isBlank {
                indent += source[spot] == NMarkdownUnit.tab ? 4 - indent % 4 : 1
                spot += 1
            }
            lines.append(Line(start: start, end: end, shift: spot - start, indent: indent))
            start = end + 1
        }
        lineEnd = lines.count
        // One line past the end, so a rule may look at the next line without asking.
        lines.append(Line(start: source.count, end: source.count, shift: 0, indent: 0))
    }

    func parse() {
        read(from: 0, to: lineEnd)
    }

    func read(from start: Int, to end: Int) {
        var row = start
        var hasEmptyLines = false
        while row < end {
            while row < lineEnd, isEmpty(row) {
                row += 1
            }
            line = row
            if row >= end || lines[row].indent < blockIndent {
                break
            }
            if level >= Self.deepest {
                line = end
                break
            }
            block(row, end)
            tight = !hasEmptyLines
            if isEmpty(line - 1) {
                hasEmptyLines = true
            }
            row = line
            if row < end, isEmpty(row) {
                hasEmptyLines = true
                row += 1
                line = row
            }
        }
    }

    private func block(_ row: Int, _ end: Int) {
        let found = table(row, end, silent: false) || code(row, end) || fence(row, end, silent: false)
            || quote(row, end, silent: false) || rule(row, silent: false) || list(row, end, silent: false)
            || reference(row) || html(row, end, silent: false) || heading(row, silent: false)
            || underlinedHeading(row, end)
        if !found {
            paragraph(row, end)
        }
    }

    /// Whether a block that may interrupt a paragraph (or a reference) starts here.
    func endsParagraph(_ row: Int, _ end: Int) -> Bool {
        table(row, end, silent: true) || endsQuote(row, end)
    }

    /// Whether a block starts here that ends a quote's or a table's loose lines.
    func endsQuote(_ row: Int, _ end: Int) -> Bool {
        endsList(row, end) || list(row, end, silent: true) || html(row, end, silent: true)
            || heading(row, silent: true)
    }

    func endsList(_ row: Int, _ end: Int) -> Bool {
        fence(row, end, silent: true) || quote(row, end, silent: true) || rule(row, silent: true)
    }

    // MARK: Reading

    /// The unit at `index`, 0 past the end.
    func unit(_ index: Int) -> UInt16 {
        index < source.count ? source[index] : 0
    }

    /// Where the line's text starts.
    func text(_ row: Int) -> Int {
        lines[row].start + lines[row].shift
    }

    func isEmpty(_ row: Int) -> Bool {
        text(row) >= lines[row].end
    }

    /// Four columns or more past the block around it: indented code, never another block's start.
    func isIndented(_ row: Int) -> Bool {
        lines[row].indent - blockIndent >= 4
    }

    func skip(_ unit: UInt16, from start: Int) -> Int {
        var spot = start
        while spot < source.count, source[spot] == unit {
            spot += 1
        }
        return spot
    }

    func skipBlanks(from start: Int) -> Int {
        var spot = start
        while spot < source.count, source[spot].isBlank {
            spot += 1
        }
        return spot
    }

    func string(_ range: Range<Int>) -> String {
        NMarkdownLinks.string(source, range)
    }

    func lineText(_ row: Int) -> String {
        string(text(row)..<max(text(row), lines[row].end))
    }

    /// The lines without `indent` columns of their indent, and with the last newline only when `lastBreak` is set.
    func string(_ rows: Range<Int>, indent: Int, lastBreak: Bool) -> String {
        var out: [UInt16] = []
        for row in rows {
            let line = lines[row]
            let isLast = row + 1 == rows.upperBound && !lastBreak
            let end = min(source.count, isLast ? line.end : line.end + 1)
            var first = line.start
            var columns = 0
            while first < end, columns < indent {
                if source[first] == NMarkdownUnit.tab {
                    columns += 4 - (columns + line.offset) % 4
                } else if source[first] == NMarkdownUnit.space || first - line.start < line.shift {
                    columns += 1
                } else {
                    break
                }
                first += 1
            }
            if columns > indent {
                out.append(contentsOf: Array(repeating: NMarkdownUnit.space, count: columns - indent))
            }
            if first < end {
                out.append(contentsOf: source[first..<end])
            }
        }
        return String(decoding: out, as: UTF16.self)
    }

    // MARK: Writing

    /// Adds a token and returns its place, to change it later.
    @discardableResult
    func push(_ kind: NMarkdownToken.Kind, _ tag: String = "", line: Int = 0, content: String = "") -> Int {
        var token = NMarkdownToken(kind: kind, tag: tag, content: content, block: true, line: line)
        if kind == .close {
            level -= 1
        }
        token.level = level
        if kind == .open {
            level += 1
        }
        tokens.append(token)
        return tokens.count - 1
    }

    func push(_ tag: String, line: Int, inline content: String) {
        push(.open, tag, line: line)
        push(.inline, line: line, content: content)
        push(.close, tag)
    }

    static func trimmed(_ text: String) -> String {
        text.trimmingCharacters(in: CharacterSet(charactersIn: " \t\n\r"))
    }
}
