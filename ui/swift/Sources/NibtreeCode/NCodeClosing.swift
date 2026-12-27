/// Brackets and quotes that close by themselves (`closeBrackets` of `@codemirror/autocomplete`).
struct NCodeClosing {
    let source: NCodeSource
    let language: NCodeLanguage
    /// Closing brackets that nobody typed: typing one there goes over it.
    let closed: [Int]

    private static let before = Set(")]}:;>".utf16)
    private static let quotes = Set("'\"`".utf16)

    static func mayMatter(_ sign: UInt16) -> Bool {
        quotes.contains(sign) || NCodeBrackets.closers.contains(sign) || NCodeBrackets.closer(of: sign) != nil
    }

    /// `closeBrackets.brackets` of the language's data.
    private var signs: [UInt16] {
        switch language {
        case .ts, .tsx, .js, .go, .sql, .shell, .swift: Array("([{'\"`".utf16)
        case .json: Array("[{\"".utf16)
        default: Array("([{'\"".utf16)
        }
    }

    /// Whether three of a quote are one.
    private func isTripled(_ quote: UInt16) -> Bool {
        switch language {
        case .python: true
        case .kotlin: quote == UInt16(ascii: "\"")
        default: false
        }
    }

    /// Letters that may stand before a string.
    private var prefixes: [String] {
        switch language {
        case .python:
            ["f", "fr", "rf", "r", "u", "b", "br", "rb", "F", "FR", "RF", "R", "U", "B", "BR", "RB"]
        case .cpp: ["L", "u", "U", "u8", "LR", "UR", "uR", "u8R", "R"]
        case .rust: ["b", "r", "br"]
        case .php: ["b", "B"]
        default: []
        }
    }

    // MARK: Typing

    /// What a sign does at all carets; nil when it is only a sign, at one of them too.
    func strokes(_ sign: UInt16, at carets: NCodeCarets) -> [NCodeStroke]? {
        for open in signs {
            let close = NCodeBrackets.closer(of: open) ?? open
            if sign == open {
                return all(carets) { close == open ? quoted(open, at: $0) : opened(open, close, at: $0) }
            }
            if sign == close, closed.contains(carets.main.range.lowerBound) {
                return all(carets) { caret in
                    guard caret.isEmpty, source.unit(caret.head) == close else {
                        return nil
                    }
                    return over(caret.head, close, count: 1)
                }
            }
        }
        return nil
    }

    private func all(_ carets: NCodeCarets, _ stroke: (NCodeCaret) -> NCodeStroke?) -> [NCodeStroke]? {
        var strokes: [NCodeStroke] = []
        for caret in carets.all {
            guard let next = stroke(caret) else {
                return nil
            }
            strokes.append(next)
        }
        return strokes
    }

    private func string(_ units: UInt16...) -> String { String(decoding: units, as: UTF16.self) }

    private func opened(_ open: UInt16, _ close: UInt16, at caret: NCodeCaret) -> NCodeStroke? {
        guard caret.isEmpty else {
            return wrapped(open, close, caret)
        }
        let next = source.unit(caret.head)
        guard next.map({ $0.isSpace || Self.before.contains($0) }) ?? true else {
            return nil
        }
        return pair(string(open, close), at: caret.head)
    }

    /// Words at a caret that stays behind the first of them. The second was not typed.
    private func pair(_ words: String, at place: Int) -> NCodeStroke {
        NCodeStroke([NCodeChange(at: place, words)], caret: NCodeCaret(place + 1), closed: place + 1)
    }

    private func wrapped(_ open: UInt16, _ close: UInt16, _ caret: NCodeCaret) -> NCodeStroke {
        let range = caret.range
        return NCodeStroke(
            [NCodeChange(at: range.lowerBound, string(open)), NCodeChange(at: range.upperBound, string(close))],
            caret: NCodeCaret(anchor: caret.anchor + 1, head: caret.head + 1), closed: range.upperBound + 1)
    }

    /// Goes over signs that are there. They are put in again, so they count as typed.
    private func over(_ place: Int, _ sign: UInt16, count: Int) -> NCodeStroke {
        let signs = String(decoding: Array(repeating: sign, count: count), as: UTF16.self)
        return NCodeStroke(signs, over: place..<place + count)
    }

    private func quoted(_ quote: UInt16, at caret: NCodeCaret) -> NCodeStroke? {
        guard caret.isEmpty else {
            return wrapped(quote, quote, caret)
        }
        let (place, isTripled) = (caret.head, isTripled(quote))
        if source.unit(place) == quote {
            if startsString(place) {
                return pair(string(quote, quote), at: place)
            }
            guard closed.contains(place) else {
                return nil
            }
            let isEnd = isTripled && source.slice(place..<place + 3) == [quote, quote, quote]
            return over(place, quote, count: isEnd ? 3 : 1)
        }
        if isTripled, place >= 2, source.slice(place - 2..<place) == [quote, quote],
            let start = stringStart(place - 2), startsString(start)
        {
            return pair(string(quote, quote, quote, quote), at: place)
        }
        guard !isWord(source.scalar(after: place)), stringStart(place) != nil, !isInString(place, quote) else {
            return nil
        }
        return pair(string(quote, quote), at: place)
    }

    // MARK: Strings

    private func isWord(_ scalar: Unicode.Scalar?) -> Bool {
        scalar.map { NCodeWords(language).isWord($0) } ?? false
    }

    /// Where a string that has its quote at a place would start, with the letters before it; nil behind a word.
    private func stringStart(_ place: Int) -> Int? {
        if !isWord(source.scalar(before: place)) {
            return place
        }
        for prefix in prefixes {
            let start = place - prefix.utf16.count
            if start >= 0, source.slice(start..<place) == Array(prefix.utf16), !isWord(source.scalar(before: start)) {
                return start
            }
        }
        return nil
    }

    /// A string begins right here.
    private func startsString(_ place: Int) -> Bool {
        let tones = source.tones(in: place..<place + 2)
        guard tones.count == 2, tones[0] == .string, tones[1] == .string else {
            return false
        }
        // Without an ink it was typed just now.
        return place == 0 || source.tone(place - 1).map { $0 != .string } ?? false
    }

    /// Whether a place is in a string of this quote, or right behind it.
    private func isInString(_ place: Int, _ quote: UInt16) -> Bool {
        var start = source.starts[source.line(at: place)]
        if start > 0, source.tone(start - 1) == .string {
            // It goes over several lines.
            let first = max(0, start - NCodeBrackets.reach)
            let tones = source.tones(in: first..<start)
            start = first + ((tones.lastIndex { $0 != .string } ?? -1) + 1)
        }
        let (units, tones) = (source.slice(start..<place), source.tones(in: start..<place))
        var open: UInt16?
        var isEscaped = false
        var end = -1
        for (index, unit) in units.enumerated() {
            if isEscaped {
                isEscaped = false
            } else if open != nil, unit == UInt16(ascii: "\\") {
                isEscaped = true
            } else if Self.quotes.contains(unit), tones[index].map({ $0 == .string }) ?? true {
                if open == nil {
                    open = unit
                } else if open == unit {
                    (open, end) = (nil, index)
                }
            }
        }
        return open == quote || (open == nil && end >= 0 && end == units.count - 1 && units[end] == quote)
    }

    // MARK: Backspace

    func deletion(at carets: NCodeCarets) -> [NCodeStroke]? {
        all(carets) { caret in
            let (place, around) = (caret.head, source.slice(max(0, caret.head - 1)..<caret.head + 1))
            guard caret.isEmpty, place > 0, around.count == 2, signs.contains(around[0]),
                around[1] == NCodeBrackets.closer(of: around[0]) ?? around[0]
            else {
                return nil
            }
            return NCodeStroke([NCodeChange(place - 1..<place + 1, "")], caret: NCodeCaret(place - 1))
        }
    }
}
