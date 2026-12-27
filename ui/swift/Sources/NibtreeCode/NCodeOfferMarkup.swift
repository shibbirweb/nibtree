/// The tag that somebody is typing.
struct NCodeOfferTag {
    /// Where its `<` is.
    let place: Int
    let isClosing: Bool
    /// Its name as far as the caret.
    let name: Range<Int>
    /// What comes after the name; nil while that is still being typed.
    let rest: Range<Int>?

    private static let most = 10_000

    init?(before caret: Int, in source: NCodeSource) {
        var isTag = false
        let found = source.back(from: caret, to: max(0, caret - Self.most)) { unit, _ in
            isTag = unit == UInt16(ascii: "<")
            return isTag || unit == UInt16(ascii: ">")
        }
        guard let found, isTag else {
            return nil
        }
        let units = source.slice(found + 1..<caret)
        isClosing = units.first == UInt16(ascii: "/")
        let start = isClosing ? 1 : 0
        let length = units.dropFirst(start).prefix(while: \.isMarkupName).count
        guard units.count == start + length || length > 0 else {
            // `a < b`, `<!doctype`.
            return nil
        }
        place = found
        name = found + 1 + start..<found + 1 + start + length
        rest = name.upperBound < caret ? name.upperBound..<caret : nil
    }
}

/// Tags, attributes and their values in a page (`htmlCompletionFor` of `@codemirror/lang-html`).
extension NCodeOfferSearch {
    func markup() -> NCodeOfferGroup? {
        guard let tag = NCodeOfferTag(before: caret, in: source) else {
            return isAsked && source.tone(max(0, caret - 1)) != .comment ? tagInText() : nil
        }
        guard let rest = tag.rest else {
            let open = NCodeTags.open(around: tag.place..<caret, in: source)
            let hasEnd = source.slice(caret..<caret + 5).contains(UInt16(ascii: ">"))
            let end = hasEnd ? "" : ">"
            let slash = tag.isClosing ? "" : "/"
            let closers = open.unclosed.enumerated().map { index, name in
                NCodeOffer(slash + name, .type, apply: slash + name + end, boost: 99 - index)
            }
            if tag.isClosing {
                return group(from: tag.name.lowerBound, closers, .markup(starts: [], needsStart: false))
            }
            return group(
                from: tag.name.lowerBound, children(of: open.all.first).map { NCodeOffer($0, .type) } + closers,
                .markup(starts: ["/"], needsStart: false))
        }
        let name = String(decoding: source.slice(tag.name), as: UTF16.self)
        return tag.isClosing ? nil : attribute(in: rest, of: name)
    }

    private func children(of name: String?) -> [String] {
        name.flatMap { NCodeOfferPage.shared.children[$0] } ?? NCodeOfferPage.shared.tags
    }

    /// Between two tags, only when somebody asks.
    private func tagInText() -> NCodeOfferGroup {
        let open = NCodeTags.open(around: caret..<caret, in: source)
        let closers = open.unclosed.enumerated().map { NCodeOffer("</\($1)>", .type, boost: 99 - $0) }
        return group(
            from: caret, children(of: open.all.first).map { NCodeOffer("<" + $0, .type) } + closers,
            .markup(starts: ["</", "<"], needsStart: true))
    }

    /// The attribute at the caret: its name, or its value.
    private func attribute(in rest: Range<Int>, of tag: String) -> NCodeOfferGroup? {
        let units = source.slice(rest)
        var (place, name) = (0, 0..<0)
        func skipSpace() {
            place += units[place...].prefix { $0.isSpace || $0 == UInt16(ascii: "/") }.count
        }
        while true {
            skipSpace()
            name = place..<place + units[place...].prefix(while: \.isMarkupName).count
            place = name.upperBound
            guard place < units.count else {
                return names(from: rest.lowerBound + name.lowerBound, of: tag)
            }
            let hasValue = units[place...].first { !$0.isSpace } == UInt16(ascii: "=")
            guard hasValue else {
                // A sign that is no name goes over.
                place += name.isEmpty ? 1 : 0
                continue
            }
            place += units[place...].prefix { $0.isSpace }.count + 1
            place += units[place...].prefix { $0.isSpace }.count
            let quote = place < units.count && "\"'".utf16.contains(units[place]) ? units[place] : nil
            let start = place + (quote == nil ? 0 : 1)
            let end = units[start...].firstIndex { unit in quote.map { unit == $0 } ?? unit.isSpace }
            guard let end else {
                return values(
                    of: String(decoding: units[name], as: UTF16.self), in: tag, from: rest.lowerBound + start,
                    quote: quote)
            }
            place = end + 1
            if place == units.count, quote != nil {
                // Right behind its quote.
                return nil
            }
        }
    }

    private func names(from start: Int, of tag: String) -> NCodeOfferGroup {
        let page = NCodeOfferPage.shared
        let names = (page.attributes[tag] ?? []) + page.common
        return group(
            from: start, names.map { NCodeOffer($0.name, .property) }, .markup(starts: [], needsStart: false))
    }

    private func values(of name: String, in tag: String, from start: Int, quote: UInt16?) -> NCodeOfferGroup? {
        let page = NCodeOfferPage.shared
        let found = page.common.first { $0.name == name && !$0.values.isEmpty }
            ?? page.attributes[tag]?.first { $0.name == name }
        guard let values = found?.values, !values.isEmpty else {
            return nil
        }
        let sign = quote.map { String(decoding: [$0], as: UTF16.self) }
        let end = source.unit(caret) == quote ? "" : sign ?? "\""
        let offers = values.map { NCodeOffer($0, .constant, apply: (sign == nil ? "\"" : "") + $0 + end) }
        return group(from: start, offers, .value(quote: quote))
    }
}

/// What a page may have in it, read from the lists once.
struct NCodeOfferPage: Sendable {
    static let shared = NCodeOfferPage()

    struct Attribute: Sendable {
        let name: String
        let values: [String]
    }

    let tags: [String]
    /// The attributes of every tag.
    let common: [Attribute]
    let attributes: [String: [Attribute]]
    /// Only for tags that may not have every other in them.
    let children: [String: [String]]

    private init() {
        tags = NCodeOfferLists.tags.split(separator: " ").map(String.init)
        common = Self.attributes(NCodeOfferLists.commonAttributes)
        attributes = Self.byTag(NCodeOfferLists.attributes).mapValues(Self.attributes)
        children = Self.byTag(NCodeOfferLists.children).mapValues { $0.split(separator: " ").map(String.init) }
    }

    /// `a: href target=_blank,_self; area: alt`.
    private static func byTag(_ list: String) -> [String: String] {
        let pairs = list.split(separator: ";").map { $0.split(separator: ":", maxSplits: 1) }
        return Dictionary(
            pairs.compactMap { $0.count == 2 ? ($0[0].filter { $0 != " " }, String($0[1])) : nil },
            uniquingKeysWith: { first, _ in first })
    }

    /// A value has `~` for a space.
    private static func attributes(_ list: String) -> [Attribute] {
        list.split(separator: " ").map { word in
            let parts = word.split(separator: "=", maxSplits: 1)
            return Attribute(
                name: String(parts[0]),
                values: parts.count == 2
                    ? parts[1].split(separator: ",").map { String($0.map { $0 == "~" ? " " : $0 }) } : [])
        }
    }
}
