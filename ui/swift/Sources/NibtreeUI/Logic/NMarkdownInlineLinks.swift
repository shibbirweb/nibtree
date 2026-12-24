/// Links, images and raw tags.
extension NMarkdownInline {
    private static let tags = NPattern(
        "^(?:\(NMarkdownBlocks.openTag)|\(NMarkdownBlocks.closeTag)|<!---?>|<!--(?:[^-]|-[^-]|--[^>])*-->"
            + "|<[?][\\s\\S]*?[?]>|<![a-z][^>]*>|<!\\[CDATA\\[[\\s\\S]*?\\]\\]>)")
    private static let mail = NPattern(
        "^[a-z0-9.!#$%&'*+/=?^_`\\{|\\}~-]+@[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?"
            + "(?:\\.[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?)*$")
    private static let address = NPattern("^[a-z][a-z0-9+.-]{1,31}:[^<>\\x00-\\x20]*$")
    private static let scheme = Set("abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789+-.".utf16)

    private struct Target {
        let address: String
        let title: String
        /// Just after the link.
        let end: Int
    }

    private func skipSpace(from start: Int) -> Int {
        var index = start
        while index < end, source[index].isBlank || source[index] == .newline {
            index += 1
        }
        return index
    }

    /// The `]` that closes the bracket at `start`, or nil. A link may not hold another one (`nested` false).
    private func labelEnd(_ start: Int, nested: Bool) -> Int? {
        let before = spot
        defer { spot = before }
        spot = start + 1
        var depth = 1
        while spot < end {
            let marker = source[spot]
            if marker == NMarkdownUnit.endBracket {
                depth -= 1
                if depth == 0 {
                    return spot
                }
            }
            let from = spot
            skipToken()
            if marker == NMarkdownUnit.bracket {
                if from == spot - 1 {
                    depth += 1
                } else if !nested {
                    return nil
                }
            }
        }
        return nil
    }

    /// `(address "title")` after a label, or nil.
    private func inlineTarget(_ start: Int) -> Target? {
        guard start < end, source[start] == NMarkdownUnit.open else {
            return nil
        }
        var index = skipSpace(from: start + 1)
        var (address, title) = ("", "")
        if let found = NMarkdownLinks.destination(source, from: index, to: end) {
            let normal = NMarkdownLinks.normalize(found.text)
            if NMarkdownLinks.isAllowed(normal) {
                address = normal
                index = found.end
            }
            let next = skipSpace(from: index)
            if next > index, let quoted = NMarkdownLinks.title(source, from: next, to: end) {
                title = quoted.text
                index = skipSpace(from: quoted.end)
            } else {
                index = next
            }
        }
        guard index < end, source[index] == NMarkdownUnit.close else {
            return nil
        }
        return Target(address: address, title: title, end: index + 1)
    }

    /// `[name]` after a label, or the label itself as the name, or nil when nothing has that name.
    private func namedTarget(_ label: Range<Int>) -> Target? {
        var name = label
        var index = label.upperBound + 1
        if index < end, source[index] == NMarkdownUnit.bracket, let stop = labelEnd(index, nested: true) {
            if stop > index + 1 {
                name = (index + 1)..<stop
            }
            index = stop + 1
        }
        let key = NMarkdownLinks.label(NMarkdownLinks.string(source, name))
        return references[key].map { Target(address: $0.address, title: $0.title, end: index) }
    }

    func link(_ silent: Bool) -> Bool {
        guard source[spot] == NMarkdownUnit.bracket, let stop = labelEnd(spot, nested: false) else {
            return false
        }
        let label = (spot + 1)..<stop
        guard let target = inlineTarget(stop + 1) ?? namedTarget(label) else {
            return false
        }
        if !silent {
            let outerEnd = end
            open(target)
            spot = label.lowerBound
            end = label.upperBound
            linkDepth += 1
            read()
            linkDepth -= 1
            push(.close, "a")
            end = outerEnd
        }
        spot = target.end
        return true
    }

    private func open(_ target: Target) {
        push(.open, "a")
        var attributes = [(name: "href", value: target.address)]
        if !target.title.isEmpty {
            attributes.append((name: "title", value: target.title))
        }
        tokens[tokens.count - 1].attributes = attributes
    }

    func image(_ silent: Bool) -> Bool {
        guard source[spot] == NMarkdownUnit.bang, spot + 1 < end, source[spot + 1] == NMarkdownUnit.bracket,
            let stop = labelEnd(spot + 1, nested: true)
        else {
            return false
        }
        let label = (spot + 2)..<stop
        let isInline = stop + 1 < end && source[stop + 1] == NMarkdownUnit.open
        guard let target = isInline ? inlineTarget(stop + 1) : namedTarget(label) else {
            return false
        }
        if !silent {
            push(.image, "img")
            let words = Self.parse(NMarkdownLinks.string(source, label), references: references)
            var attributes = [(name: "src", value: target.address), (name: "alt", value: Self.plain(words))]
            if !target.title.isEmpty {
                attributes.append((name: "title", value: target.title))
            }
            tokens[tokens.count - 1].attributes = attributes
        }
        spot = target.end
        return true
    }

    /// The words without their tags, for an image's text.
    private static func plain(_ tokens: [NMarkdownToken]) -> String {
        tokens.map { token in
            switch token.kind {
            case .softBreak, .hardBreak: "\n"
            case .image: token.attributes.first { $0.name == "alt" }?.value ?? ""
            default: token.content
            }
        }.joined()
    }

    private func pushLink(_ address: String, text: String) {
        open(Target(address: address, title: "", end: 0))
        push(.text, content: text)
        push(.close, "a")
    }

    /// `<https://...>` or `<name@host>`.
    func autolink(_ silent: Bool) -> Bool {
        guard source[spot] == NMarkdownUnit.less,
            let stop = source[(spot + 1)..<end].firstIndex(where: {
                $0 == NMarkdownUnit.greater || $0 == NMarkdownUnit.less
            }), source[stop] == NMarkdownUnit.greater
        else {
            return false
        }
        let text = NMarkdownLinks.string(source, (spot + 1)..<stop)
        let isAddress = Self.address.matches(text)
        guard isAddress || Self.mail.matches(text) else {
            return false
        }
        let address = NMarkdownLinks.normalize(isAddress ? text : "mailto:" + text)
        guard NMarkdownLinks.isAllowed(address) else {
            return false
        }
        if !silent {
            pushLink(address, text: NMarkdownLinks.shown(text))
        }
        spot = stop + 1
        return true
    }

    /// An address in plain text, found at its `://`: what stands before it is already in `pending`.
    func bareLink(_ silent: Bool) -> Bool {
        guard linkDepth <= 0, source[spot] == NMarkdownUnit.colon, spot + 2 < end,
            source[spot + 1] == NMarkdownUnit.slash, source[spot + 2] == NMarkdownUnit.slash
        else {
            return false
        }
        let least = spot - min(10, pending.count, spot)
        var start = spot
        while start > least, Self.scheme.contains(source[start - 1]) {
            start -= 1
        }
        guard start < spot, source[start].isLetter else {
            return false
        }
        let before = spot - start
        var length = NMarkdownLinks.bareLength(NMarkdownLinks.string(source, start..<source.count))
        // Marks of emphasis around it are not its own.
        while length > 0, source[start + length - 1] == NMarkdownUnit.star {
            length -= 1
        }
        guard length > before else {
            return false
        }
        if !silent {
            let text = NMarkdownLinks.string(source, start..<(start + length))
            pending.removeLast(before)
            pushLink(NMarkdownLinks.normalize(text), text: NMarkdownLinks.shown(text))
        }
        spot += length - before
        return true
    }

    /// A raw HTML tag or comment.
    func tag(_ silent: Bool) -> Bool {
        guard source[spot] == NMarkdownUnit.less, spot + 2 < end else {
            return false
        }
        let next = source[spot + 1]
        guard next.isLetter || [NMarkdownUnit.bang, NMarkdownUnit.slash, UInt16(ascii: "?")].contains(next),
            let length = Self.tags.first(NMarkdownLinks.string(source, spot..<source.count))?.length
        else {
            return false
        }
        if !silent {
            let text = NMarkdownLinks.string(source, spot..<(spot + length))
            push(.html, content: text)
            linkDepth += Self.linkStep(text)
        }
        spot += length
        return true
    }

    /// 1 for a raw `<a>`, -1 for its end.
    static func linkStep(_ tag: String) -> Int {
        let name = tag.lowercased().prefix { !$0.isWhitespace && $0 != ">" }
        return name == "<a" ? 1 : name == "</a" ? -1 : 0
    }
}
