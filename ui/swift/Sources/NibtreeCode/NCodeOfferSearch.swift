/// The text around a caret with its inks, copied so that its words can be looked for away from the main thread.
package struct NCodeOfferQuestion: Sendable {
    /// A line may be a whole file: no more than this of it is copied, before the caret and after it.
    static let most = 400_000

    let units: [UInt16]
    let tones: [NCodeInk.Tone?]
    /// Where the copy starts in the text.
    let start: Int
    package let caret: Int
    package let language: NCodeLanguage
    /// Somebody asked for the list by a key.
    package let isAsked: Bool

    package init(_ source: NCodeSource, caret: Int, language: NCodeLanguage, isAsked: Bool) {
        let line = source.line(at: caret)
        let first = max(source.starts[max(0, line - NCodeNearWords.lines)], caret - Self.most)
        let last = min(line + NCodeNearWords.lines, source.starts.count - 1)
        let end = min(source.range(ofLine: last).upperBound, caret + Self.most)
        units = source.slice(first..<end)
        tones = source.tones(in: first..<end)
        start = first
        self.caret = caret
        self.language = language
        self.isAsked = isAsked
    }

    /// Everything that fits there, from each source that has something.
    package func groups() -> [NCodeOfferGroup] {
        let (units, tones) = (units, tones)
        let source = NCodeSource(
            length: units.count, starts: NCodeStarts.all(in: units), units: { Array(units[$0]) },
            tones: { Array(tones[$0]) })
        let search = NCodeOfferSearch(
            source: source, caret: caret - start, language: language.inside(source, at: caret - start),
            isAsked: isAsked)
        return search.groups().map { $0.moved(by: start) }
    }
}

extension NCodeOfferGroup {
    func moved(by shift: Int) -> NCodeOfferGroup {
        NCodeOfferGroup(start: start + shift, least: least + shift, offers: offers, signs: signs)
    }

    private init(start: Int, least: Int, offers: [NCodeOffer], signs: NCodeOfferSigns) {
        self.start = start
        self.least = least
        self.offers = offers
        self.signs = signs
    }

    /// Whether the list may stay when this much is typed. `text` gives the units of a range.
    package func holds(to caret: Int, text: (Range<Int>) -> [UInt16]) -> Bool {
        caret >= start && signs.allow(text(start..<caret))
    }
}

/// Looks for the words that fit at a caret. The web asks its syntax tree; here the inks and the signs before it say
/// where it is.
struct NCodeOfferSearch {
    let source: NCodeSource
    let caret: Int
    let language: NCodeLanguage
    let isAsked: Bool

    /// Nobody looks further back for the start of a word (`matchBefore`).
    private static let back = 250

    func groups() -> [NCodeOfferGroup] {
        let own: NCodeOfferGroup? =
            switch language {
            case .css: styles()
            case .html, .svelte: markup()
            case .xml: closingTag()
            default: listed()
            }
        return [own, near()].compactMap { $0 }.filter { !$0.offers.isEmpty }
    }

    /// The units before the caret on its line.
    var before: [UInt16] {
        let start = source.range(ofLine: source.line(at: caret)).lowerBound
        return source.slice(max(start, caret - Self.back)..<caret)
    }

    func group(from start: Int, _ offers: [NCodeOffer], _ signs: NCodeOfferSigns) -> NCodeOfferGroup {
        NCodeOfferGroup(from: start, to: caret, isAsked: isAsked, offers, signs)
    }

    /// Words of the text. Prose and plain text get them only by the key, so that writing a sentence opens no list.
    private func near() -> NCodeOfferGroup? {
        guard isAsked || (language != .plain && language != .md) else {
            return nil
        }
        let words = NCodeWords(language)
        let token = String(decoding: before, as: UTF16.self).unicodeScalars.reversed().prefix(while: words.isWord)
        let length = token.reduce(0) { $0 + ($1.value > 0xFFFF ? 2 : 1) }
        guard isAsked || length > 0 else {
            return nil
        }
        let start = caret - length
        let found = NCodeNearWords.words(near: caret, in: source, language, without: start)
        return group(from: start, found.map { NCodeOffer($0) }, .words(language))
    }

    // MARK: Lists

    /// The keywords and names that a language always has.
    private func listed() -> NCodeOfferGroup? {
        guard let list = NCodeOfferList.of(language) else {
            return nil
        }
        let before = before
        // From the first unit that can start a word of the list, as far as all after it can go on with it.
        let rest = before.reversed().prefix { $0.isASCIIWord || list.rest.contains($0) }.count
        let tail = before.suffix(rest)
        let start = tail.firstIndex { $0.isASCIIWord || list.first.contains($0) }
        let token = start.map { before.count - $0 } ?? 0
        guard isAsked || token > 0, mayHaveKeywords(before, token) else {
            return nil
        }
        return group(from: caret - token, list.offers, .list(first: list.first, rest: list.rest))
    }

    /// Not where a name is made or a member is asked for, nor in strings and comments (`dontComplete`). Languages with
    /// a list of plain words have no such rule.
    private func mayHaveKeywords(_ before: [UInt16], _ token: Int) -> Bool {
        guard [.ts, .tsx, .js, .go, .python, .sql].contains(language) else {
            return true
        }
        let tone = caret > 0 ? source.tone(caret - 1) : nil
        let isInText = tone == .string || tone == .comment
        guard !isInText || before.isEmpty else {
            return false
        }
        let head = before.dropLast(token)
        let isMember = head.last == UInt16(ascii: ".")
        if language == .sql {
            return !(isMember && token == 0)
        }
        if isMember {
            return false
        }
        if language == .python {
            return true
        }
        if tone == .tag || tone == .attribute || (token > 0 && tone == .property) {
            return false
        }
        let words = String(decoding: head, as: UTF16.self).split { !$0.isLetter }
        let isNamed = head.last == UInt16(ascii: " ") && token > 0
        let maker = words.last.map(String.init) ?? ""
        return !(isNamed && Self.makers.contains(maker) && endsWithWord(head))
    }

    private static let makers: Set = [
        "const", "let", "var", "function", "class", "interface", "type", "enum", "func", "namespace",
    ]

    private func endsWithWord(_ units: ArraySlice<UInt16>) -> Bool {
        units.last { !$0.isSpace }?.isLetter ?? false
    }

    // MARK: XML

    /// The name of the tag that a `</` closes.
    private func closingTag() -> NCodeOfferGroup? {
        guard let tag = NCodeOfferTag(before: caret, in: source), tag.isClosing, tag.rest == nil,
            let open = NCodeTags.open(around: tag.place..<caret, in: source).unclosed.first
        else {
            return nil
        }
        return group(
            from: tag.name.lowerBound, [NCodeOffer(open + ">", .type)], .markup(starts: [], needsStart: false))
    }
}
