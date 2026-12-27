/// One word that a code editor offers to finish what somebody types: a `Completion` of `@codemirror/autocomplete`.
package struct NCodeOffer: Hashable, Sendable {
    /// What it is, which its badge shows. A word of the text has none.
    package enum Kind: String, CaseIterable, Sendable {
        case function, method, property, `class`, variable, namespace, interface, type, `enum`, constant, keyword, text
    }

    package let label: String
    package let kind: Kind?
    /// What is put in when that is not the label, such as a closing tag with its end.
    package let apply: String?
    /// Moves it up the list, or down below zero.
    package let boost: Int

    package init(_ label: String, _ kind: Kind? = nil, apply: String? = nil, boost: Int = 0) {
        self.label = label
        self.kind = kind
        self.apply = apply
        self.boost = boost
    }

    /// Which of two with the same label stays (`score` in `@codemirror/autocomplete`).
    var worth: Int { boost * 100 + (apply == nil ? 0 : 10) + (kind == nil ? 0 : 1) }
}

/// Which units may come after a group's start while its list stays open (`validFor`).
package enum NCodeOfferSigns: Hashable, Sendable {
    /// The words of a language.
    case words(NCodeLanguage)
    /// `\w` and the signs that the words of a list have beside it.
    case list(first: Set<UInt16>, rest: Set<UInt16>)
    /// A name in a style sheet, a variable's with its two dashes.
    case styles
    /// A name in markup, after one of these starts or, when it needs none, without.
    case markup(starts: [String], needsStart: Bool)
    /// The value of an attribute up to its quote, or to a space without one.
    case value(quote: UInt16?)

    package func allow(_ units: [UInt16]) -> Bool {
        switch self {
        case .words(let language):
            let words = NCodeWords(language)
            return !units.isEmpty && String(decoding: units, as: UTF16.self).unicodeScalars.allSatisfy(words.isWord)
        case .list(let first, let rest):
            guard let start = units.first else {
                return first.isEmpty && rest.isEmpty
            }
            return (start.isASCIIWord || first.contains(start))
                && units.dropFirst().allSatisfy { $0.isASCIIWord || rest.contains($0) }
        case .styles:
            return units.allSatisfy { $0.isASCIIWord || $0 == UInt16(ascii: "-") }
        case .markup(let starts, let needsStart):
            let start = starts.map { Array($0.utf16) }.first { units.starts(with: $0) }
            return (start != nil || !needsStart) && units.dropFirst(start?.count ?? 0).allSatisfy(\.isMarkupName)
        case .value(let quote):
            if let quote {
                return !units.contains(quote)
            }
            return units.allSatisfy { !$0.isSpace && !"<>='\"".utf16.contains($0) }
        }
    }
}

extension UInt16 {
    /// JavaScript's `\w`.
    var isASCIIWord: Bool { isLetter || isDigit || self == UInt16(ascii: "_") }

    /// `[:\-\.\w\u00b7-\uffff]`.
    var isMarkupName: Bool { isASCIIWord || self >= 0xB7 || ":-.".utf16.contains(self) }
}

/// Words from one source, all for the same start (a `CompletionResult`).
package struct NCodeOfferGroup: Sendable {
    /// Where what they take the place of starts. It ends at the caret.
    package let start: Int
    /// Backspace before this closes the list.
    package let least: Int
    package let offers: [NCodeOffer]
    package let signs: NCodeOfferSigns

    init(from start: Int, to caret: Int, isAsked: Bool, _ offers: [NCodeOffer], _ signs: NCodeOfferSigns) {
        self.start = start
        self.offers = offers
        self.signs = signs
        least = min(caret, start + (isAsked ? 0 : 1))
    }
}

/// A row of the list.
package struct NCodeOfferRow: Hashable, Sendable {
    package let offer: NCodeOffer
    package let start: Int
    /// The letters of the label that were typed, in UTF-16 units.
    package let matches: [Range<Int>]
    let score: Int
}
