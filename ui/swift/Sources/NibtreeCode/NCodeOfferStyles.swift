/// Properties, values and selectors in a style sheet (`cssCompletionSource` of `@codemirror/lang-css`).
extension NCodeOfferSearch {
    private static let dash = UInt16(ascii: "-")

    func styles() -> NCodeOfferGroup? {
        let tone = caret > 0 ? source.tone(caret - 1) : nil
        guard tone != .string, tone != .comment else {
            return nil
        }
        let before = before
        let token = before.reversed().prefix { $0.isASCIIWord || $0 == Self.dash }.count
        let start = caret - token
        let word = before.suffix(token)
        if start > 0, source.unit(start - 1) == UInt16(ascii: "@") {
            return group(from: start - 1, NCodeOfferList.rules, .list(first: [UInt16(ascii: "@")], rest: [Self.dash]))
        }
        guard isAsked || token > 0, word.first?.isDigit != true else {
            return nil
        }
        // The statement so far, and the bracket it is in.
        let ends = Set("{};".utf16)
        let first = source.back(from: start) { unit, _ in ends.contains(unit) }.map { $0 + 1 } ?? 0
        let statement = source.slice(first..<start)
        let opener = source.opener(before: start)
        let isInList = opener.map { source.unit($0) != UInt16(ascii: "{") } ?? false
        let isInBlock = opener.map { !isInList || self.isInBlock($0) } ?? false
        if word.starts(with: [Self.dash, Self.dash]) || (isAsked && token == 0 && isVariable(opener)) {
            return isInList || statement.contains(UInt16(ascii: ":"))
                ? group(from: start, variables(), .styles) : nil
        }
        switch statement.last {
        case UInt16(ascii: "."), UInt16(ascii: "#"), UInt16(ascii: "%"): return nil
        default: break
        }
        if isInBlock, statement.contains(UInt16(ascii: ":")) {
            return group(from: start, NCodeOfferList.values, .styles)
        }
        guard !isInList else {
            return nil
        }
        if statement.last == UInt16(ascii: ":") {
            let isElement = statement.dropLast().last == UInt16(ascii: ":")
            return isElement ? nil : group(from: start, NCodeOfferList.pseudoClasses, .styles)
        }
        if isInBlock {
            return group(from: start, NCodeOfferList.properties, .styles)
        }
        return token > 0 ? group(from: start, NCodeOfferList.styledTags, .styles) : nil
    }

    /// A bracket of another kind is in a block.
    private func isInBlock(_ opener: Int) -> Bool {
        source.opener(before: opener).map { source.unit($0) == UInt16(ascii: "{") } ?? false
    }

    private func isVariable(_ opener: Int?) -> Bool {
        opener.map { String(decoding: source.slice(max(0, $0 - 3)..<$0), as: UTF16.self) == "var" } ?? false
    }

    /// The names that the sheet itself gives values to.
    private func variables() -> [NCodeOffer] {
        let units = source.slice(0..<source.length)
        var (names, seen, place): ([NCodeOffer], Set<String>, Int) = ([], [], 0)
        while place + 2 < units.count {
            let isBegun = place > 0 && (units[place - 1].isASCIIWord || units[place - 1] == Self.dash)
            guard !isBegun, units[place] == Self.dash, units[place + 1] == Self.dash else {
                place += 1
                continue
            }
            let stop = place + units[place...].prefix { $0.isASCIIWord || $0 == Self.dash }.count
            if units[stop...].first(where: { !$0.isSpace }) == UInt16(ascii: ":") {
                let name = String(decoding: units[place..<stop], as: UTF16.self)
                if seen.insert(name).inserted {
                    names.append(NCodeOffer(name, .variable))
                }
            }
            place = stop
        }
        return names
    }
}
