/// The words that a language always has, from the lists that `ui/swift/scripts/code-words.ts` writes.
struct NCodeOfferList: Sendable {
    let offers: [NCodeOffer]
    /// The signs that a word of it may start with, and those it may have later, beside `\w`.
    let first: Set<UInt16>
    let rest: Set<UInt16>

    private init(_ kinds: [(kind: String, words: String)], boost: Int = 0) {
        offers = Self.offers(kinds, boost: boost)
        let words = offers.map { Array($0.label.utf16) }
        first = Set(words.compactMap(\.first).filter { !$0.isASCIIWord })
        rest = Set(words.flatMap { $0.dropFirst() }.filter { !$0.isASCIIWord })
    }

    /// A kind that is not known gives words without a badge.
    private static func offers(_ kinds: [(kind: String, words: String)], boost: Int = 0) -> [NCodeOffer] {
        kinds.flatMap { kind, words in
            words.split(separator: " ").map { NCodeOffer(String($0), NCodeOffer.Kind(rawValue: kind), boost: boost) }
        }
    }

    private static let typescript = NCodeOfferList(NCodeOfferLists.typescript)
    private static let javascript = NCodeOfferList(NCodeOfferLists.javascript)
    private static let go = NCodeOfferList(NCodeOfferLists.go)
    private static let python = NCodeOfferList(NCodeOfferLists.python)
    /// Below the words of the text, as on the web.
    private static let sql = NCodeOfferList(NCodeOfferLists.sql, boost: -1)
    private static let kotlin = NCodeOfferList(NCodeOfferLists.kotlin)
    private static let csharp = NCodeOfferList(NCodeOfferLists.csharp)
    private static let ruby = NCodeOfferList(NCodeOfferLists.ruby)
    private static let shell = NCodeOfferList(NCodeOfferLists.shell)

    static func of(_ language: NCodeLanguage) -> NCodeOfferList? {
        switch language {
        case .ts, .tsx: typescript
        case .js: javascript
        case .go: go
        case .python: python
        case .sql: sql
        case .kotlin: kotlin
        case .csharp: csharp
        case .ruby: ruby
        case .shell: shell
        default: nil
        }
    }

    // MARK: Style sheets

    static let properties = offers(NCodeOfferLists.cssProperties).map {
        NCodeOffer($0.label, .property, apply: $0.label + ": ")
    }
    static let values = offers(NCodeOfferLists.cssValues)
    static let pseudoClasses = offers(NCodeOfferLists.cssPseudoClasses)
    static let rules = offers(NCodeOfferLists.cssRules)
    static let styledTags = offers(NCodeOfferLists.cssTags)
}
