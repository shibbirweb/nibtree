/// Colors Markdown (CommonMark, as the web's `markdown()`) block by block. What is inside a paragraph or a heading is
/// `NCodeMarkdownInline`'s.
struct NCodeMarkdown {
    /// The tags that start a block of HTML wherever they begin a line.
    private static let blockTags: Set<String> = [
        "address", "article", "aside", "blockquote", "body", "center", "details", "dd", "dialog", "div", "dl", "dt",
        "fieldset", "figcaption", "figure", "footer", "form", "h1", "h2", "h3", "h4", "h5", "h6", "head", "header",
        "hr", "html", "iframe", "legend", "li", "link", "main", "menu", "nav", "ol", "p", "param", "section",
        "summary", "table", "tbody", "td", "tfoot", "th", "thead", "title", "tr", "ul",
    ]
    /// The tags whose block goes on to their closing tag, blank lines included.
    private static let rawTags: Set<String> = ["pre", "script", "style", "textarea"]

    private let sheet: NCodeSheet
    /// Every line without its newline.
    private let lines: [Range<Int>]
    private var row = 0
    private var inList = false

    static func paint(_ sheet: NCodeSheet, _ range: Range<Int>) {
        var page = NCodeMarkdown(sheet: sheet, range: range)
        while page.row < page.lines.count {
            page.block()
        }
    }

    private init(sheet: NCodeSheet, range: Range<Int>) {
        self.sheet = sheet
        var lines: [Range<Int>] = []
        var start = range.lowerBound
        for index in range where sheet.unit(index) == .newline {
            lines.append(start..<index)
            start = index + 1
        }
        lines.append(start..<range.upperBound)
        self.lines = lines
    }

    private func afterSpaces(_ range: Range<Int>) -> Int {
        sheet.skip(from: range.lowerBound, to: range.upperBound) { $0.isSpace }
    }

    /// The end of the run of `unit` that starts at `start`.
    private func runEnd(_ unit: UInt16, from start: Int, to end: Int) -> Int {
        sheet.skip(from: start, to: end) { $0 == unit }
    }

    private mutating func block() {
        let line = lines[row]
        let content = marks(line)
        let text = afterSpaces(content)
        if text == line.upperBound {
            row += 1
            return
        }
        let marked = content.lowerBound > line.lowerBound
        if !marked, text == line.lowerBound {
            inList = false
        }
        if !marked, !inList, text - line.lowerBound >= 4 {
            // Indented code has no colors.
            row += 1
            return
        }
        let rest = text..<line.upperBound
        if let fence = fence(rest) {
            fenced(rest, fence)
        } else if let level = headingEnd(rest) {
            heading(rest, marks: text..<level)
        } else if isRule(rest) {
            row += 1
        } else if let name = blockTag(rest) {
            markup(from: text, tag: name)
        } else if !definition(rest) {
            paragraph(from: text)
        }
    }

    // MARK: Marks

    /// Colors the line's quote and list marks and returns what follows them.
    private mutating func marks(_ line: Range<Int>) -> Range<Int> {
        var start = line.lowerBound
        while start < line.upperBound {
            let mark = afterSpaces(start..<line.upperBound)
            guard let stop = markEnd(mark..<line.upperBound) else {
                break
            }
            sheet.mark(mark..<stop, .meta)
            inList = inList || sheet.unit(mark) != UInt16(ascii: ">")
            start = stop
        }
        return start..<line.upperBound
    }

    /// The end of the quote or list mark at the start of `text`, or nil when there is none.
    private func markEnd(_ text: Range<Int>) -> Int? {
        let (start, end) = (text.lowerBound, text.upperBound)
        guard start < end else {
            return nil
        }
        let unit = sheet.unit(start)
        if unit == UInt16(ascii: ">") {
            return start + 1
        }
        var stop = start
        if [UInt16(ascii: "-"), UInt16(ascii: "*"), UInt16(ascii: "+")].contains(unit) {
            if isRule(text) {
                return nil
            }
            stop += 1
        } else {
            let digits = sheet.skip(from: start, to: end) { $0.isDigit }
            let sign = digits < end ? sheet.unit(digits) : 0
            guard digits > start, digits - start < 10, sign == UInt16(ascii: ".") || sign == UInt16(ascii: ")") else {
                return nil
            }
            stop = digits + 1
        }
        return stop == end || sheet.unit(stop).isSpace ? stop : nil
    }

    /// `---`, `* * *` or `___`.
    private func isRule(_ text: Range<Int>) -> Bool {
        let unit = sheet.unit(text.lowerBound)
        guard [UInt16(ascii: "-"), UInt16(ascii: "*"), UInt16(ascii: "_")].contains(unit) else {
            return false
        }
        let marks = sheet.text[text].filter { !$0.isSpace }
        return marks.count >= 3 && marks.allSatisfy { $0 == unit }
    }

    // MARK: Blocks

    /// The end of the backticks or tildes that open a code block, or nil.
    private func fence(_ text: Range<Int>) -> Int? {
        let unit = sheet.unit(text.lowerBound)
        guard unit == UInt16(ascii: "`") || unit == UInt16(ascii: "~") else {
            return nil
        }
        let stop = runEnd(unit, from: text.lowerBound, to: text.upperBound)
        let inline = unit == UInt16(ascii: "`") && sheet.text[stop..<text.upperBound].contains(unit)
        return stop - text.lowerBound >= 3 && !inline ? stop : nil
    }

    private mutating func fenced(_ text: Range<Int>, _ stop: Int) {
        let unit = sheet.unit(text.lowerBound)
        sheet.mark(text.lowerBound..<stop, .meta)
        sheet.mark(afterSpaces(stop..<text.upperBound)..<text.upperBound, .property)
        row += 1
        while row < lines.count {
            let line = lines[row]
            row += 1
            let start = sheet.skip(from: line.lowerBound, to: line.upperBound) {
                $0.isSpace || $0 == UInt16(ascii: ">")
            }
            let end = runEnd(unit, from: start, to: line.upperBound)
            if end - start >= stop - text.lowerBound, afterSpaces(end..<line.upperBound) == line.upperBound {
                sheet.mark(start..<end, .meta)
                return
            }
        }
    }

    /// The end of a heading's `#` marks, or nil.
    private func headingEnd(_ text: Range<Int>) -> Int? {
        let stop = runEnd(UInt16(ascii: "#"), from: text.lowerBound, to: text.upperBound)
        let count = stop - text.lowerBound
        return (1...6).contains(count) && (stop == text.upperBound || sheet.unit(stop).isSpace) ? stop : nil
    }

    private mutating func heading(_ text: Range<Int>, marks: Range<Int>) {
        var end = text.upperBound
        while end > marks.upperBound, sheet.unit(end - 1).isSpace {
            end -= 1
        }
        var closing = end
        while closing > marks.upperBound, sheet.unit(closing - 1) == UInt16(ascii: "#") {
            closing -= 1
        }
        if closing == end || !sheet.unit(closing - 1).isSpace {
            closing = end
        }
        NCodeMarkdownInline.paint(sheet, marks.upperBound..<closing)
        sheet.mark(marks, .meta)
        sheet.mark(closing..<end, .meta)
        sheet.change(text) { $0.bold = true }
        row += 1
    }

    /// The name of the tag (or `!`, for a comment) that starts a block of HTML here, or nil.
    private func blockTag(_ text: Range<Int>) -> String? {
        let start = text.lowerBound
        guard sheet.unit(start) == UInt16(ascii: "<"), text.count > 1 else {
            return nil
        }
        let next = sheet.unit(start + 1)
        if next == UInt16(ascii: "!") || next == UInt16(ascii: "?") {
            return "!"
        }
        let nameStart = next == UInt16(ascii: "/") ? start + 2 : start + 1
        let nameEnd = sheet.skip(from: nameStart, to: text.upperBound) {
            $0.isLetter || $0.isDigit || $0 == UInt16(ascii: "-")
        }
        guard nameEnd > nameStart, sheet.unit(nameStart).isLetter, sheet.unit(nameEnd) != UInt16(ascii: ":") else {
            return nil
        }
        let name = sheet.string(nameStart..<nameEnd).lowercased()
        if Self.blockTags.contains(name) || Self.rawTags.contains(name) {
            return name
        }
        // Any other tag, when it is all the line holds.
        guard let close = sheet.find(">", in: nameEnd..<text.upperBound) else {
            return nil
        }
        return afterSpaces(close + 1..<text.upperBound) == text.upperBound ? name : nil
    }

    private mutating func markup(from start: Int, tag: String) {
        let comment = sheet.has("<!--", at: start, before: lines[row].upperBound)
        let closer: String? = comment ? "-->" : Self.rawTags.contains(tag) ? "</" + tag : nil
        var end = lines[row].upperBound
        while row < lines.count {
            let line = lines[row]
            if closer == nil, afterSpaces(line) == line.upperBound {
                break
            }
            end = line.upperBound
            row += 1
            if let closer, sheet.find(closer, in: max(start, line.lowerBound)..<line.upperBound) != nil {
                break
            }
        }
        if comment {
            sheet.mark(start..<end, .comment)
        } else {
            NCodeMarkup.paint(sheet, start..<end, matching: false)
        }
    }

    /// `[label]: address "title"`.
    private mutating func definition(_ text: Range<Int>) -> Bool {
        guard sheet.unit(text.lowerBound) == UInt16(ascii: "["), let close = sheet.find("]:", in: text),
            close > text.lowerBound + 1
        else {
            return false
        }
        let address = afterSpaces(close + 2..<text.upperBound)
        guard address < text.upperBound else {
            return false
        }
        let addressEnd = sheet.skip(from: address, to: text.upperBound) { !$0.isSpace }
        sheet.mark(text.lowerBound..<close + 1, .property)
        sheet.mark(close + 1..<close + 2, .meta)
        sheet.change(address..<addressEnd) { $0.underline = true }
        sheet.mark(afterSpaces(addressEnd..<text.upperBound)..<text.upperBound, .string)
        row += 1
        return true
    }

    /// Lines up to a blank one or another block. A line of `=` or `-` under them makes them a heading.
    private mutating func paragraph(from start: Int) {
        var end = lines[row].upperBound
        row += 1
        while row < lines.count {
            let line = lines[row]
            let text = afterSpaces(line)..<line.upperBound
            if text.isEmpty {
                break
            }
            let unit = sheet.unit(text.lowerBound)
            if unit == UInt16(ascii: "=") || unit == UInt16(ascii: "-") {
                let stop = runEnd(unit, from: text.lowerBound, to: text.upperBound)
                if afterSpaces(stop..<text.upperBound) == text.upperBound {
                    NCodeMarkdownInline.paint(sheet, start..<end)
                    sheet.mark(text.lowerBound..<stop, .meta)
                    sheet.change(start..<stop) { $0.bold = true }
                    row += 1
                    return
                }
            }
            if markEnd(text) != nil || fence(text) != nil || headingEnd(text) != nil || isRule(text) {
                break
            }
            end = line.upperBound
            row += 1
        }
        NCodeMarkdownInline.paint(sheet, start..<end)
    }
}
