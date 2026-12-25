import Foundation

/// Reads the words of one block: emphasis, code, links, images, raw tags. A port of markdown-it's inline parser with
/// its `html` and `linkify` options on. Each rule reads what starts at `spot`, moves past it and says so; a `silent`
/// one adds no tokens (a link looks for its closing bracket that way). Links are in NMarkdownInlineLinks.
final class NMarkdownInline {
    struct Delimiter {
        let marker: UInt16
        var length: Int
        /// The token its mark is in.
        let token: Int
        /// The delimiter that closes it, or -1.
        var end = -1
        var opens: Bool
        var closes: Bool
    }

    private static let deepest = 100

    let source: [UInt16]
    let references: [String: NMarkdownBlocks.Reference]
    var spot = 0
    var end: Int
    var tokens: [NMarkdownToken] = []
    /// Text read and not yet in a token.
    var pending: [UInt16] = []
    var linkDepth = 0
    private var level = 0
    private var skips: [Int: Int] = [:]
    /// The marks of the tag being read, of the tags around it, and of the ones already closed.
    private var delimiters: [Delimiter] = []
    private var outer: [[Delimiter]] = []
    private var closed: [[Delimiter]] = []

    init(_ text: String, references: [String: NMarkdownBlocks.Reference]) {
        source = Array(text.utf16)
        end = source.count
        self.references = references
    }

    static func parse(_ text: String, references: [String: NMarkdownBlocks.Reference]) -> [NMarkdownToken] {
        let inline = NMarkdownInline(text, references: references)
        inline.read()
        for var group in [inline.delimiters] + inline.closed where !group.isEmpty {
            NMarkdownEmphasis.pair(&group)
            NMarkdownEmphasis.strike(group, &inline.tokens)
            NMarkdownEmphasis.stress(group, &inline.tokens)
        }
        return joined(inline.tokens)
    }

    /// Neighboring texts as one token.
    private static func joined(_ tokens: [NMarkdownToken]) -> [NMarkdownToken] {
        var out: [NMarkdownToken] = []
        for token in tokens {
            if token.isText, let last = out.last, last.isText {
                out[out.count - 1].content += token.content
            } else {
                out.append(token)
            }
        }
        return out
    }

    /// Reads up to `end`.
    func read() {
        while spot < end {
            if level < Self.deepest, rule(silent: false) {
                continue
            }
            pending.append(source[spot])
            spot += 1
        }
        flush()
    }

    /// Moves past the next thing without adding it.
    func skipToken() {
        let start = spot
        if let known = skips[start] {
            spot = known
            return
        }
        if level >= Self.deepest {
            spot = end
        } else {
            level += 1
            let found = rule(silent: true)
            level -= 1
            if !found {
                spot += 1
            }
        }
        skips[start] = spot
    }

    private func rule(silent: Bool) -> Bool {
        text(silent) || bareLink(silent) || lineBreak(silent) || escape(silent) || code(silent)
            || marks(silent) || link(silent) || image(silent) || autolink(silent) || tag(silent) || entity(silent)
    }

    func unit(_ index: Int) -> UInt16 {
        index < source.count ? source[index] : 0
    }

    // MARK: Writing

    func flush() {
        if pending.isEmpty {
            return
        }
        tokens.append(NMarkdownToken(kind: .text, content: String(decoding: pending, as: UTF16.self)))
        pending = []
    }

    func push(_ kind: NMarkdownToken.Kind, _ tag: String = "", content: String = "") {
        flush()
        if kind == .close {
            level -= 1
            closed.append(delimiters)
            delimiters = outer.popLast() ?? []
        }
        tokens.append(NMarkdownToken(kind: kind, tag: tag, content: content))
        if kind == .open {
            level += 1
            outer.append(delimiters)
            delimiters = []
        }
    }

    // MARK: Rules

    private func text(_ silent: Bool) -> Bool {
        var stop = spot
        while stop < end, !NMarkdownUnit.stops.contains(source[stop]) {
            stop += 1
        }
        if stop == spot {
            return false
        }
        if !silent {
            pending.append(contentsOf: source[spot..<stop])
        }
        spot = stop
        return true
    }

    private func lineBreak(_ silent: Bool) -> Bool {
        guard source[spot] == .newline else {
            return false
        }
        if !silent {
            var spaces = 0
            while pending.last == NMarkdownUnit.space {
                pending.removeLast()
                spaces += 1
            }
            push(spaces >= 2 ? .hardBreak : .softBreak)
        }
        spot += 1
        skipBlanks()
        return true
    }

    private func skipBlanks() {
        while spot < end, source[spot].isBlank {
            spot += 1
        }
    }

    private func escape(_ silent: Bool) -> Bool {
        guard source[spot] == NMarkdownUnit.backslash, spot + 1 < end else {
            return false
        }
        let next = source[spot + 1]
        if next == .newline {
            if !silent {
                push(.hardBreak)
            }
            spot += 2
            skipBlanks()
            return true
        }
        let isMark = NMarkdownUnit.punctuation.contains(next)
        if !silent {
            push(.special, content: isMark ? NMarkdownLinks.string(source, (spot + 1)..<(spot + 2)) : "\\")
        }
        spot += isMark ? 2 : 1
        return true
    }

    private func code(_ silent: Bool) -> Bool {
        guard source[spot] == NMarkdownUnit.backtick else {
            return false
        }
        let start = spot
        let open = run(from: start)
        var next = open
        while next < end {
            if source[next] != NMarkdownUnit.backtick {
                next += 1
                continue
            }
            let stop = run(from: next)
            if stop - next == open - start {
                if !silent {
                    push(.code, "code", content: codeText(open..<next))
                }
                spot = stop
                return true
            }
            next = stop
        }
        if !silent {
            pending.append(contentsOf: source[start..<open])
        }
        spot = open
        return true
    }

    /// The end of the run of one mark that starts at `start`.
    private func run(from start: Int) -> Int {
        var stop = start
        while stop < end, source[stop] == source[start] {
            stop += 1
        }
        return stop
    }

    /// Code on one line, without the space at both ends that lets it start with a backtick.
    private func codeText(_ range: Range<Int>) -> String {
        let space = NMarkdownUnit.space
        var units = source[range].map { $0 == .newline ? space : $0 }
        if units.count > 2, units.first == space, units.last == space, units.contains(where: { $0 != space }) {
            units = Array(units[1..<(units.count - 1)])
        }
        return String(decoding: units, as: UTF16.self)
    }

    private func entity(_ silent: Bool) -> Bool {
        guard source[spot] == NMarkdownUnit.amp, let found = NMarkdownEntity.at(spot, in: source) else {
            return false
        }
        if !silent {
            push(.special, content: found.text)
        }
        spot = found.end
        return true
    }

    /// `*`, `_` and `~~`, kept as text until the whole block is read and their pairs are known.
    private func marks(_ silent: Bool) -> Bool {
        let marker = source[spot]
        let strikes = marker == NMarkdownUnit.tilde
        guard !silent, strikes || marker == NMarkdownUnit.star || marker == NMarkdownUnit.underscore else {
            return false
        }
        let stop = run(from: spot)
        let length = stop - spot
        if strikes, length < 2 {
            return false
        }
        let sides = NMarkdownEmphasis.sides(
            source, spot..<stop, end: end, splitsWords: marker != NMarkdownUnit.underscore)
        let mark = NMarkdownLinks.string(source, spot..<(spot + 1))
        if strikes, length % 2 == 1 {
            push(.text, content: mark)
        }
        for _ in 0..<(strikes ? length / 2 : length) {
            push(.text, content: strikes ? mark + mark : mark)
            delimiters.append(
                Delimiter(
                    marker: marker, length: strikes ? 0 : length, token: tokens.count - 1, opens: sides.opens,
                    closes: sides.closes))
        }
        spot = stop
        return true
    }
}
