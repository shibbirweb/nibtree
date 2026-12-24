import Foundation

/// Pairs the `*`, `_` and `~~` of a block by CommonMark's rules, as markdown-it does.
enum NMarkdownEmphasis {
    typealias Delimiter = NMarkdownInline.Delimiter

    /// Whether a run of marks may open and close: what it touches on each side decides.
    static func sides(
        _ units: [UInt16], _ run: Range<Int>, end: Int, splitsWords: Bool
    ) -> (opens: Bool, closes: Bool) {
        let before = run.lowerBound > 0 ? scalar(units, endingAt: run.lowerBound - 1) : " "
        let after = run.upperBound < end ? scalar(units, at: run.upperBound) : " "
        let (spaceBefore, spaceAfter) = (isSpace(before), isSpace(after))
        let (markBefore, markAfter) = (isMark(before), isMark(after))
        let left = !spaceAfter && (!markAfter || spaceBefore || markBefore)
        let right = !spaceBefore && (!markBefore || spaceAfter || markAfter)
        return (left && (splitsWords || !right || markBefore), right && (splitsWords || !left || markAfter))
    }

    private static func scalar(_ units: [UInt16], at index: Int) -> Unicode.Scalar {
        let stop = min(units.count, index + 2)
        return String(decoding: units[index..<stop], as: UTF16.self).unicodeScalars.first ?? " "
    }

    private static func scalar(_ units: [UInt16], endingAt index: Int) -> Unicode.Scalar {
        let start = max(0, index - 1)
        return String(decoding: units[start...index], as: UTF16.self).unicodeScalars.last ?? " "
    }

    private static func isSpace(_ scalar: Unicode.Scalar) -> Bool {
        scalar.properties.generalCategory == .spaceSeparator || (9...13).contains(scalar.value)
    }

    private static func isMark(_ scalar: Unicode.Scalar) -> Bool {
        switch scalar.properties.generalCategory {
        case .connectorPunctuation, .dashPunctuation, .openPunctuation, .closePunctuation, .initialPunctuation,
            .finalPunctuation, .otherPunctuation, .mathSymbol, .currencySymbol, .modifierSymbol, .otherSymbol:
            true
        default:
            false
        }
    }

    /// Finds each closing mark's opening one. `jumps` skips the marks already paired, and `lowest` keeps, per kind of
    /// closer, below which no opener can be, so a long run of marks is not searched again and again.
    static func pair(_ marks: inout [Delimiter]) {
        struct Kind: Hashable {
            let marker: UInt16
            let opens: Bool
            let length: Int
        }
        var lowest: [Kind: Int] = [:]
        var header = 0
        var lastToken = -2
        var jumps: [Int] = []
        for closer in marks.indices {
            jumps.append(0)
            if marks[header].marker != marks[closer].marker || lastToken != marks[closer].token - 1 {
                header = closer
            }
            lastToken = marks[closer].token
            guard marks[closer].closes else {
                continue
            }
            let kind = Kind(
                marker: marks[closer].marker, opens: marks[closer].opens, length: marks[closer].length % 3)
            let least = lowest[kind] ?? -1
            var opener = header - jumps[header] - 1
            let first = opener
            var found = false
            while opener > least {
                if matches(marks[opener], marks[closer]) {
                    let jump = opener > 0 && !marks[opener - 1].opens ? jumps[opener - 1] + 1 : 0
                    jumps[closer] = closer - opener + jump
                    jumps[opener] = jump
                    marks[closer].opens = false
                    marks[opener].end = closer
                    marks[opener].closes = false
                    lastToken = -2
                    found = true
                    break
                }
                opener -= jumps[opener] + 1
            }
            if !found {
                lowest[kind] = first
            }
        }
    }

    private static func matches(_ opener: Delimiter, _ closer: Delimiter) -> Bool {
        guard opener.marker == closer.marker, opener.opens, opener.end < 0 else {
            return false
        }
        // CommonMark's rule of three, for marks that could be either.
        let isOdd = (opener.closes || closer.opens) && (opener.length + closer.length) % 3 == 0
            && (opener.length % 3 != 0 || closer.length % 3 != 0)
        return !isOdd
    }

    /// Turns paired `~~` into `<s>`.
    static func strike(_ marks: [Delimiter], _ tokens: inout [NMarkdownToken]) {
        var lone: [Int] = []
        for mark in marks where mark.marker == NMarkdownUnit.tilde && mark.end >= 0 {
            let close = marks[mark.end].token
            tokens[mark.token] = NMarkdownToken(kind: .open, tag: "s")
            tokens[close] = NMarkdownToken(kind: .close, tag: "s")
            if close > 0, tokens[close - 1].isText, tokens[close - 1].content == "~" {
                lone.append(close - 1)
            }
        }
        // An odd run's single `~` goes after the closing tags.
        for index in lone.reversed() {
            var last = index + 1
            while last < tokens.count, tokens[last].kind == .close, tokens[last].tag == "s" {
                last += 1
            }
            tokens.swapAt(index, last - 1)
        }
    }

    /// Turns paired `*` and `_` into `<em>`, and two pairs side by side into `<strong>`.
    static func stress(_ marks: [Delimiter], _ tokens: inout [NMarkdownToken]) {
        var index = marks.count - 1
        while index >= 0 {
            let mark = marks[index]
            guard mark.end >= 0, mark.marker != NMarkdownUnit.tilde else {
                index -= 1
                continue
            }
            let close = marks[mark.end]
            let isStrong = index > 0 && marks[index - 1].end == mark.end + 1 && marks[index - 1].marker == mark.marker
                && marks[index - 1].token == mark.token - 1 && marks[mark.end + 1].token == close.token + 1
            let tag = isStrong ? "strong" : "em"
            tokens[mark.token] = NMarkdownToken(kind: .open, tag: tag)
            tokens[close.token] = NMarkdownToken(kind: .close, tag: tag)
            if isStrong {
                tokens[marks[index - 1].token].content = ""
                tokens[marks[mark.end + 1].token].content = ""
                index -= 1
            }
            index -= 1
        }
    }
}
