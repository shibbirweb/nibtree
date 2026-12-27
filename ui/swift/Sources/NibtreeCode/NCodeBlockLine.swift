/// Some lines of code while their blocks are read, and what is around a sign in them.
struct NCodeBlockLine {
    let units: [UInt16]
    let tones: [NCodeInk.Tone?]
    /// Where they begin in the text.
    let start: Int
    let language: NCodeLanguage

    static let scripts = ["script", "style"].map { Array($0.utf16) }
    /// Tags of HTML without an end.
    static let empty = [
        "area", "base", "br", "col", "embed", "hr", "img", "input", "link", "meta", "param", "source", "track", "wbr",
    ].map { Array($0.utf16) }
    private static let names = ["import", "export", "const", "let", "var"].map { Array($0.utf16) }
    private static let types = ["struct", "interface"].map { Array($0.utf16) }
    private static let lists = ["import", "const", "var", "type"].map { Array($0.utf16) }

    func unit(_ index: Int) -> UInt16? { units.indices.contains(index) ? units[index] : nil }

    /// Where the line of an index ends.
    func end(after index: Int) -> Int { units[index...].firstIndex(of: .newline) ?? units.count }

    /// Behind the next such sign of the same line, or at the line's end.
    func index(after unit: UInt16, from index: Int) -> Int {
        var next = index
        while next < units.count, units[next] != .newline {
            next += 1
            if units[next - 1] == unit {
                break
            }
        }
        return next
    }

    /// Three of the same quote.
    func isTriple(at index: Int) -> Bool {
        let unit = units[index]
        return (unit == .quote || unit == .apostrophe) && self.unit(index + 1) == unit && self.unit(index + 2) == unit
    }

    /// A `/*` in a comment that began before it, as in `// a /* b`, begins none.
    func isFirstComment(_ index: Int) -> Bool {
        index == 0 || units[index - 1] == .newline || tones[index - 1] != .comment
            || (index > 1 && units[index - 1] == .slash && units[index - 2] == .star)
    }

    // MARK: Brackets

    /// Whether the web folds what this bracket opens.
    func folds(at index: Int) -> Bool {
        switch (units[index], language) {
        case (.openBrace, .ts), (.openBrace, .tsx), (.openBrace, .js), (.openBrace, .html), (.openBrace, .svelte):
            // Not the names of an import, nor `const { a } =`, nor what is put into a text.
            unit(index - 1) != .dollar && !Self.names.contains(word(before: index))
        case (.openBrace, .go): !Self.types.contains(word(before: index))
        case (.openBrace, _): true
        case (.openSquare, .json): true
        case (.openSquare, .ts), (.openSquare, .tsx), (.openSquare, .js), (.openSquare, .html), (.openSquare, .svelte),
            (.openSquare, .php), (.openSquare, .python):
            // `a[0]` is no list.
            !isValue(before: index) && !Self.names.contains(word(before: index))
        case (.openSquare, .rust): unit(index - 1) == .exclamation
        case (.openRound, .rust): isValue(before: index) || unit(index - 1) == .exclamation
        case (.openRound, .go): Self.lists.contains(word(before: index))
        case (.openRound, .php): word(before: index) == Array("array".utf16)
        default: false
        }
    }

    private func isValue(before index: Int) -> Bool {
        guard index > 0 else {
            return false
        }
        let unit = units[index - 1]
        return unit.isLetter || unit.isDigit || unit == .underscore || unit == .closeRound || unit == .closeSquare
            || unit == .greater
    }

    /// The word before a sign in its line, over spaces.
    private func word(before index: Int) -> [UInt16] {
        var end = index
        while end > 0, units[end - 1] == 32 {
            end -= 1
        }
        var start = end
        while start > 0, units[start - 1].isLetter || units[start - 1].isDigit || units[start - 1] == .underscore {
            start -= 1
        }
        return Array(units[start..<end])
    }

    // MARK: Tags

    /// The name of a tag begins here. In scripts the inks know it; `<>` is a tag there too.
    func isTag(at index: Int) -> Bool {
        guard let unit = unit(index) else {
            return false
        }
        if language.isMarkup {
            return unit.isLetter || unit == .underscore
        }
        if unit == .greater {
            // Not `Map<>`.
            let before = index > 1 ? units[index - 2] : 32
            return units[index - 1] == .slash || !(before.isLetter || before.isDigit)
        }
        return tones[index] == .tag
    }

    func name(at index: Int) -> [UInt16] {
        guard index < units.count else {
            return []
        }
        return Array(
            units[index...].prefix {
                $0.isLetter || $0.isDigit || $0 == .underscore || $0 == 45 || $0 == 46 || $0 == 58 || $0 >= 128
            })
    }
}

extension NCodeLanguage {
    var isPage: Bool { self == .html || self == .svelte }
    var isMarkup: Bool { isPage || self == .xml }
    var hasTags: Bool { isMarkup || self == .tsx || self == .js }

    /// Between its tags, where the names in braces are code.
    var hasBraces: Bool { !isMarkup || self == .svelte }

    /// Without a grammar on the web nothing folds: it reads those word by word.
    package var canFold: Bool { hasBlocks || self == .yaml || self == .md }

    /// Its blocks have signs at both ends.
    var hasBlocks: Bool {
        switch self {
        case .ts, .js, .tsx, .svelte, .html, .css, .json, .python, .rust, .php, .sql, .go, .java, .xml, .cpp: true
        case .plain, .md, .yaml, .kotlin, .csharp, .swift, .ruby, .shell, .toml, .dockerfile: false
        }
    }

    var hasBlockComments: Bool {
        switch self {
        case .ts, .js, .tsx, .svelte, .html, .rust, .php, .sql, .go, .java, .cpp: true
        default: false
        }
    }
}

extension UInt16 {
    static let openBrace = UInt16(ascii: "{")
    static let closeBrace = UInt16(ascii: "}")
    static let openSquare = UInt16(ascii: "[")
    static let closeSquare = UInt16(ascii: "]")
    static let openRound = UInt16(ascii: "(")
    static let closeRound = UInt16(ascii: ")")
    static let less = UInt16(ascii: "<")
    static let greater = UInt16(ascii: ">")
    static let slash = UInt16(ascii: "/")
    static let backslash = UInt16(ascii: "\\")
    static let star = UInt16(ascii: "*")
    static let quote = UInt16(ascii: "\"")
    static let apostrophe = UInt16(ascii: "'")
    static let semicolon = UInt16(ascii: ";")
    static let dollar = UInt16(ascii: "$")
    static let exclamation = UInt16(ascii: "!")
    static let underscore = UInt16(ascii: "_")
}
