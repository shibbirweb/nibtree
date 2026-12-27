/// The right indentation of a line as soon as its first word says it: a closing bracket goes under the line of its
/// opening one, `else:` under its `if` (`indentOnInput` of `@codemirror/language`). The web asks its syntax tree; here
/// brackets, the first words of the lines above and the tags before it say it. Where they do not, the line stays.
struct NCodeOutdent {
    let source: NCodeSource
    let language: NCodeLanguage
    let indent: NCodeIndent

    /// CodeMirror's `DontIndentBeyond`.
    private static let widest = 200
    private static let words = [
        "case", "default", "end", "else", "elif", "elsif", "except", "finally", "rescue", "</", "{", "}", "]", ")",
    ]

    /// What a line starts with that has a place of its own.
    private enum Word {
        case closer, opener, label
        /// Goes under a line above that starts with one of these, with so many steps more.
        case under(Set<String>, steps: Int = 0)
        /// A closing tag; nil when its name is not typed yet.
        case tag(String?)

        var isLabel: Bool {
            if case .label = self {
                return true
            }
            return false
        }
    }

    static func mayMatter(_ letter: String, at caret: NCodeCaret, in source: NCodeSource) -> Bool {
        let word = start(letter, before: caret.range.lowerBound, in: source).word
        return words.contains { word.hasPrefix($0) }
    }

    /// The line of a place up to it, with a letter: its space and what comes after that.
    private static func start(
        _ letter: String, before place: Int, in source: NCodeSource
    ) -> (lead: Range<Int>, word: String) {
        let start = source.starts[source.line(at: place)]
        guard place - start < widest else {
            return (start..<start, "")
        }
        let units = source.slice(start..<place)
        let lead = units.prefix { $0.isSpace }
        return (start..<start + lead.count, String(decoding: units[lead.count...], as: UTF16.self) + letter)
    }

    /// The strokes with their lines indented; nil when that changes nothing. Of two carets in a line the first counts.
    /// `back` units before a caret gave way to the letter, which may be a whole word.
    func indented(
        _ strokes: [NCodeStroke], _ letter: String, at carets: NCodeCarets, back: Int = 0
    ) -> [NCodeStroke]? {
        let main = Self.start(letter, before: carets.main.range.lowerBound - back, in: source)
        guard word(main.word) != nil else {
            return nil
        }
        var (next, last, isChanged) = (strokes, -1, false)
        for (index, caret) in carets.all.enumerated() where !strokes[index].changes.isEmpty {
            let (lead, words) = Self.start(letter, before: caret.range.lowerBound - back, in: source)
            guard lead.lowerBound != last, let word = word(words) else {
                continue
            }
            last = lead.lowerBound
            guard let columns = columns(of: word, on: source.line(at: lead.lowerBound), lead: source.slice(lead))
            else {
                continue
            }
            let wanted = indent.space(columns)
            if Array(wanted.utf16) != source.slice(lead) {
                next[index].changes.insert(NCodeChange(lead, wanted), at: 0)
                next[index].move(by: wanted.utf16.count - lead.count)
                isChanged = true
            }
        }
        return isChanged ? next : nil
    }

    // MARK: Words

    /// `indentOnInput` of the language's data.
    private func word(_ words: String) -> Word? {
        if language == .html || language == .svelte {
            return Self.closedTag(words)
        }
        if words.count == 1, let unit = words.utf16.first {
            if NCodeBrackets.closers.contains(unit) {
                return closers.contains(unit) ? .closer : nil
            }
            return unit == UInt16(ascii: "{") && opensOnItsLine ? .opener : nil
        }
        switch language {
        case .ts, .tsx, .js, .xml:
            if words == "</" {
                return .tag(nil)
            }
            return language != .xml && (words == "case " || words == "default:") ? .label : nil
        case .java, .cpp: return words == "case " || words == "default:" ? .label : nil
        case .csharp: return (words.hasPrefix("case ") && words.hasSuffix(":")) || words == "default:" ? .label : nil
        case .go: return words == "case" || words == "default" ? .label : nil
        case .php: return php(words)
        case .python: return python(words)
        case .ruby: return ruby(words)
        default: return nil
        }
    }

    private var closers: Set<UInt16> {
        switch language {
        case .python, .swift: Set(")]}".utf16)
        case .json, .yaml: Set("]}".utf16)
        case .ts, .tsx, .js, .java, .cpp, .csharp, .kotlin, .php, .go, .rust, .css, .ruby: Set("}".utf16)
        default: []
        }
    }

    /// Not Rust, where the web moves such a line a step deeper.
    private var opensOnItsLine: Bool {
        switch language {
        case .ts, .tsx, .js, .java, .cpp, .csharp, .kotlin, .php: true
        default: false
        }
    }

    private static func closedTag(_ words: String) -> Word? {
        guard words.hasPrefix("</"), let end = words.unicodeScalars.last, !isNamePart(end) else {
            return nil
        }
        let name = words.dropFirst(2).dropLast()
        return !name.isEmpty && name.unicodeScalars.allSatisfy(isNamePart) ? .tag(String(name)) : nil
    }

    private static func isNamePart(_ scalar: Unicode.Scalar) -> Bool {
        scalar.isASCII && (scalar == "_" || scalar.properties.isAlphabetic || scalar.properties.numericType != nil)
    }

    private func php(_ words: String) -> Word? {
        switch words {
        case "case ", "default:": .label
        case "else", "elseif": .under(["if", "elseif", "}"])
        case "endif": .under(["if"])
        case "endfor", "endforeach", "endswitch", "endwhile": .under([String(words.dropFirst(3))])
        default: nil
        }
    }

    private func python(_ words: String) -> Word? {
        switch words {
        case "else:": return .under(["if", "elif", "for", "while", "try", "except", "async"])
        case "elif ": return .under(["if", "elif"])
        case "except ": return .under(["try", "except"])
        case "finally:": return .under(["try", "except", "else"])
        default:
            let isCase = words.hasPrefix("case ") && words.contains { $0 != " " }
                && !words.dropFirst(5).dropLast().contains(":")
            return isCase && words.count > 5 ? .under(["match"], steps: 1) : nil
        }
    }

    private func ruby(_ words: String) -> Word? {
        let blocks: Set = ["def", "class", "module", "if", "unless", "case", "while", "until", "for", "begin", "do"]
        switch words {
        case "end": return .under(blocks)
        case "else": return .under(["if", "unless", "case", "begin", "def"])
        case "elsif": return .under(["if"])
        case "rescue": return .under(["begin", "def", "do"])
        default: return nil
        }
    }

    // MARK: Columns

    private func columns(of word: Word, on line: Int, lead: [UInt16]) -> Int? {
        let start = source.starts[line]
        // In a comment or a string over several lines nothing moves.
        if start > 0, let tone = source.tone(start - 1), tone == .string || tone == .comment {
            return nil
        }
        switch word {
        case .closer: return source.opener(before: start).map { columns(ofLine: source.firstLine(of: $0)) }
        case .opener, .label: return columns(inBlockOf: start, isLabel: word.isLabel)
        case .under(let words, let steps):
            return header(words, above: line, within: indent.columns(lead)).map { $0 + steps * indent.size }
        case .tag(let name):
            return NCodeTags.open(before: start, named: name, in: source).map { columns(ofLine: source.line(at: $0)) }
        }
    }

    private func columns(ofLine line: Int) -> Int { indent.columns(source.lead(ofLine: line)) }

    /// How deep a statement is that starts in the block around a place.
    private func columns(inBlockOf place: Int, isLabel: Bool) -> Int? {
        guard let opener = source.opener(before: place) else {
            return isLabel ? nil : 0
        }
        guard source.unit(opener) == UInt16(ascii: "{") else {
            return nil
        }
        let line = source.firstLine(of: opener)
        var first = source.starts[line]
        if line > 0, source.slice(first..<opener).allSatisfy(\.isSpace) {
            // The bracket has a line of its own.
            first = source.starts[line - 1]
        }
        let head = String(decoding: source.slice(max(first, opener - 2000)..<opener), as: UTF16.self)
        let names = head.split { !$0.isLetter }
        let isSwitch = names.contains("switch") || (language == .go && names.contains("select"))
        if isLabel, !isSwitch {
            return nil
        }
        let steps = isSwitch ? (language == .go ? 0 : isLabel ? 1 : 2) : 1
        return columns(ofLine: line) + steps * indent.size
    }

    /// How deep the nearest line above is that starts with one of these words and is not closed: no line between the
    /// two is less deep or as deep.
    private func header(_ words: Set<String>, above line: Int, within columns: Int) -> Int? {
        var most = columns
        var index = line - 1
        while index >= 0, most >= 0 {
            defer { index -= 1 }
            let range = source.range(ofLine: index)
            let lead = source.lead(ofLine: index)
            let depth = indent.columns(lead)
            let start = range.lowerBound + lead.count
            guard start < range.upperBound, depth <= most else {
                continue
            }
            let tone = source.tone(start)
            if tone == .comment || tone == .string {
                continue
            }
            let units = source.slice(start..<min(range.upperBound, start + Self.widest))
            let name = units.prefix { $0.isLetter }
            let first = name.isEmpty ? units[0..<1] : name
            if words.contains(String(decoding: first, as: UTF16.self)) || (words.contains("do") && opensDo(units)) {
                return depth
            }
            most = depth - 1
        }
        return nil
    }

    /// `items.each do |item|`.
    private func opensDo(_ units: [UInt16]) -> Bool {
        var words = String(decoding: units, as: UTF16.self).split(separator: " ")
        if words.last?.hasSuffix("|") == true, let first = words.lastIndex(where: { $0.hasPrefix("|") }) {
            words.removeSubrange(first...)
        }
        return words.last == "do"
    }
}
