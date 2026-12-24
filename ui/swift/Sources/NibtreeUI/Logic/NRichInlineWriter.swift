import Foundation

/// Writes a block's words as Markdown: with as few backslashes as read back to the same words.
struct NRichInlineWriter {
    /// Where the words go.
    enum Place {
        case paragraph
        /// One line: a heading, or a table's cell.
        case line, cell
    }

    private enum Escapes: CaseIterable {
        /// None, only at the starts of lines, or every mark.
        case few, starts, all
    }

    private enum Mark: Hashable {
        case link(NRichLink), bold, italic, strike

        var sign: [UInt16] {
            switch self {
            case .bold: Array("**".utf16)
            case .italic: Array("*".utf16)
            case .strike: Array("~~".utf16)
            case .link: [NMarkdownUnit.bracket]
            }
        }
    }

    private static let marks = Set("\\`*_[]<>~&".utf16)
    private static let starters = Set("#>-+=~`*|:".utf16)

    private let runs: [NRichRun]
    private let place: Place
    private let escapes: Escapes
    private var out: [UInt16] = []
    private var active: [Mark] = []

    static func write(_ text: NRichText, _ place: Place) -> String {
        var text = text.tidied()
        if place != .paragraph {
            text = oneLine(text)
        }
        var last = ""
        for escapes in Escapes.allCases {
            var writer = NRichInlineWriter(runs: text.runs, place: place, escapes: escapes)
            last = writer.written()
            if readsBack(last, as: text, place) {
                break
            }
        }
        return place == .cell ? withBars(last) : last
    }

    private init(runs: [NRichRun], place: Place, escapes: Escapes) {
        self.runs = runs
        self.place = place
        self.escapes = escapes
    }

    private static func readsBack(_ words: String, as text: NRichText, _ place: Place) -> Bool {
        if text.isEmpty {
            return true
        }
        let blocks = NRichReader.read(place == .paragraph ? words : "# " + words).document.blocks
        return blocks.count == 1 && blocks[0].path.isEmpty && blocks[0].text == text
            && blocks[0].kind == (place == .paragraph ? .paragraph : .heading(1))
    }

    /// The words without line breaks, which have no place in a heading or a cell.
    private static func oneLine(_ text: NRichText) -> NRichText {
        var out = NRichText()
        for var run in text.runs {
            if run.atom == .lineBreak {
                run = NRichRun(text: [NMarkdownUnit.space], style: run.style)
            } else if run.atom == nil {
                run.text = run.text.map { $0 == .newline ? NMarkdownUnit.space : $0 }
            }
            out.append(run)
        }
        return out
    }

    /// A bar in a cell would end it, even in code.
    private static func withBars(_ words: String) -> String {
        words.replacingOccurrences(of: "|", with: "\\|")
    }

    // MARK: Marks

    private mutating func written() -> String {
        var index = 0
        while index < runs.count {
            if let bare = bareLink(index) {
                close(to: 0)
                out += Array(bare.words.utf16)
                index = bare.end
                continue
            }
            open(index)
            write(runs[index])
            index += 1
        }
        close(to: 0)
        return String(decoding: out, as: UTF16.self)
    }

    private static func marks(_ run: NRichRun) -> [Mark] {
        var marks: [Mark] = []
        if let link = run.style.link {
            marks.append(.link(link))
        }
        let words = run.style.marks
        marks += words.contains(.bold) ? [.bold] : []
        marks += words.contains(.italic) ? [.italic] : []
        marks += words.contains(.strike) ? [.strike] : []
        return marks
    }

    /// Closes what ends before the run at `index`, and opens what starts there, the longest outside.
    private mutating func open(_ index: Int) {
        let wanted = Self.marks(runs[index])
        let kept = active.firstIndex { !wanted.contains($0) } ?? active.count
        close(to: kept)
        let missing = wanted.filter { !active.contains($0) }.map { mark in
            (mark: mark, end: runs[index...].firstIndex { !Self.marks($0).contains(mark) } ?? runs.count)
        }
        // A link is outside of what ends with it.
        let ordered = missing.enumerated().sorted {
            $0.element.end == $1.element.end ? $0.offset < $1.offset : $0.element.end > $1.element.end
        }
        for (_, next) in ordered {
            out += next.mark.sign
            active.append(next.mark)
        }
    }

    private mutating func close(to count: Int) {
        while active.count > count {
            let mark = active.removeLast()
            if case .link(let link) = mark {
                out += Array("](\(Self.target(link.address, title: link.title)))".utf16)
            } else {
                out += mark.sign
            }
        }
    }

    private static func target(_ address: String, title: String) -> String {
        let needsMarks = address.isEmpty || address.contains { $0.isWhitespace || "()<>".contains($0) }
        let escaped = address.replacingOccurrences(of: "<", with: "\\<").replacingOccurrences(of: ">", with: "\\>")
        let words = title.replacingOccurrences(of: "\\", with: "\\\\").replacingOccurrences(of: "\"", with: "\\\"")
        return (needsMarks ? "<\(escaped)>" : address) + (title.isEmpty ? "" : " \"\(words)\"")
    }

    /// A link that only shows its own address is written as that address.
    private func bareLink(_ index: Int) -> (words: String, end: Int)? {
        let run = runs[index]
        guard escapes != .all, let link = run.style.link, link.title.isEmpty, run.atom == nil, run.style.marks.isEmpty,
            index == 0 || runs[index - 1].style.link != link,
            index + 1 == runs.count || runs[index + 1].style.link != link
        else {
            return nil
        }
        let words = String(decoding: run.text, as: UTF16.self)
        guard link.address == words || NMarkdownLinks.normalize(words) == link.address
            || link.address == "mailto:" + words
        else {
            return nil
        }
        let isFound = NMarkdownLinks.bareLength(words) == run.text.count && escapes == .few
        guard isFound || words.contains("://") || link.address.hasPrefix("mailto:") else {
            return nil
        }
        return (isFound ? words : "<\(words)>", index + 1)
    }

    // MARK: Words

    private mutating func write(_ run: NRichRun) {
        switch run.atom {
        case .image(let address, let alt, let title):
            let words = alt.replacingOccurrences(of: "\\", with: "\\\\").replacingOccurrences(of: "[", with: "\\[")
                .replacingOccurrences(of: "]", with: "\\]")
            out += Array("![\(words)](\(Self.target(address, title: title)))".utf16)
        case .lineBreak:
            out += Array("  \n".utf16)
        case nil:
            if run.style.marks.contains(.raw) {
                out += run.text
            } else if run.style.marks.contains(.code) {
                out += Self.code(run.text)
            } else {
                words(run.text)
            }
        }
    }

    /// Code between more backticks than it has in a row.
    static func code(_ units: [UInt16]) -> [UInt16] {
        let tick = NMarkdownUnit.backtick
        var (longest, current) = (0, 0)
        for unit in units {
            current = unit == tick ? current + 1 : 0
            longest = max(longest, current)
        }
        let fence = Array(repeating: tick, count: longest + 1)
        let isPadded = units.first == tick || units.last == tick
            || (units.first == NMarkdownUnit.space && units.last == NMarkdownUnit.space
                && units.contains { $0 != NMarkdownUnit.space })
        let pad = isPadded ? [NMarkdownUnit.space] : []
        return fence + pad + units + pad + fence
    }

    private mutating func words(_ units: [UInt16]) {
        for (index, unit) in units.enumerated() {
            let next = index + 1 < units.count ? units[index + 1] : 0
            if needsBackslash(units, index, unit, next) {
                out.append(NMarkdownUnit.backslash)
            }
            out.append(unit)
        }
    }

    private func needsBackslash(_ units: [UInt16], _ index: Int, _ unit: UInt16, _ next: UInt16) -> Bool {
        if escapes == .few {
            return false
        }
        if escapes == .all, Self.marks.contains(unit) || (unit == NMarkdownUnit.colon && next == NMarkdownUnit.slash) {
            return true
        }
        guard place == .paragraph else {
            // The marks that would close a heading.
            return unit == NMarkdownUnit.hash
        }
        if out.isEmpty || out.last == .newline {
            return Self.starters.contains(unit)
        }
        guard unit == NMarkdownUnit.dot || unit == NMarkdownUnit.close else {
            return false
        }
        // `1.` at the start of a line.
        let digits = out.reversed().prefix { $0.isDigit }.count
        return digits > 0 && (digits == out.count || out[out.count - digits - 1] == .newline)
    }
}
