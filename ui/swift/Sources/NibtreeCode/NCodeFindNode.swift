/// Why a pattern cannot be searched for, in words for a tooltip.
package struct NCodeFindProblem: Error, Equatable {
    package let words: String

    package init(_ words: String) {
        self.words = words
    }
}

/// A part of a JavaScript pattern, as `NCodePatternReader` reads it and `NCodePatternWriter` writes it for macOS.
indirect enum NCodeFindNode: Sendable {
    /// One character: written as macOS reads it.
    case one(String)
    /// `^` and `$`.
    case lineStart, lineEnd
    /// `\b`, or `\B` when it is none.
    case boundary(isOne: Bool)
    case sequence([NCodeFindNode])
    case choice([NCodeFindNode])
    /// With its number, or nil for `(?:`.
    case group(NCodeFindNode, number: Int?)
    case look(NCodeFindNode, isAhead: Bool, isNegative: Bool)
    case back(Int)
    case backToName(String)
    case loop(NCodeFindNode, least: Int, most: Int?, isLazy: Bool)

    /// The numbers of the groups in it, and whether each has a text whenever this part matched.
    var groups: [(number: Int, isCertain: Bool)] {
        switch self {
        case .one, .lineStart, .lineEnd, .boundary, .back, .backToName: return []
        case .sequence(let parts): return parts.flatMap(\.groups)
        case .choice(let parts): return parts.flatMap(\.groups).map { ($0.number, false) }
        case .group(let part, let number): return (number.map { [($0, true)] } ?? []) + part.groups
        case .look(let part, _, let isNegative):
            return part.groups.map { ($0.number, $0.isCertain && !isNegative) }
        case .loop(let part, let least, _, _): return part.groups.map { ($0.number, $0.isCertain && least > 0) }
        }
    }

    /// It may match texts in several ways, so that the order of trying shows in its groups.
    var hasWays: Bool {
        switch self {
        case .one, .lineStart, .lineEnd, .boundary: false
        case .back, .backToName, .choice: true
        case .sequence(let parts): parts.contains(where: \.hasWays)
        case .group(let part, _), .look(let part, _, _): part.hasWays
        case .loop(let part, let least, let most, _): least != most || part.hasWays
        }
    }
}

/// Sets of characters as JavaScript has them, for macOS to read.
enum NCodeFindSets {
    static let digits = "0-9"
    static let words = "A-Za-z0-9_"
    static let spaces =
        "\\x{9}-\\x{D}\\x{20}\\x{A0}\\x{1680}\\x{2000}-\\x{200A}\\x{2028}\\x{2029}\\x{202F}\\x{205F}\\x{3000}\\x{FEFF}"
    /// What ends a line.
    static let ends = "\\x{A}\\x{D}\\x{2028}\\x{2029}"
    static let all = "[\\x{0}-\\x{10FFFF}]"
    static let none = "[^\\x{0}-\\x{10FFFF}]"

    /// A character in a set, never a sign of the pattern.
    static func written(_ character: UInt32) -> String {
        if character < 0x80, UInt16(character).isLetter || UInt16(character).isDigit {
            return String(UnicodeScalar(UInt8(character)))
        }
        return "\\x{\(String(character, radix: 16, uppercase: true))}"
    }

    /// A character of its own. Without case macOS takes "ß" for "ss" in a text, but not in a set, as JavaScript does.
    static func one(_ character: UInt32, ignoresCase: Bool) -> String {
        guard ignoresCase else {
            return written(character)
        }
        if character < 0x80 {
            return UInt16(character).isLetter ? "[\(written(character))]" : written(character)
        }
        return "(?:[\(written(character))])"
    }

    /// The names JavaScript knows, which are fewer and stricter than those of macOS.
    static let categories: Set<String> = [
        "C", "Other", "Cc", "Control", "cntrl", "Cf", "Format", "Cn", "Unassigned", "Co", "Private_Use", "Cs",
        "Surrogate", "L", "Letter", "LC", "Cased_Letter", "Ll", "Lowercase_Letter", "Lm", "Modifier_Letter", "Lo",
        "Other_Letter", "Lt", "Titlecase_Letter", "Lu", "Uppercase_Letter", "M", "Mark", "Combining_Mark", "Mc",
        "Spacing_Mark", "Me", "Enclosing_Mark", "Mn", "Nonspacing_Mark", "N", "Number", "Nd", "Decimal_Number",
        "digit", "Nl", "Letter_Number", "No", "Other_Number", "P", "Punctuation", "punct", "Pc",
        "Connector_Punctuation", "Pd", "Dash_Punctuation", "Pe", "Close_Punctuation", "Pf", "Final_Punctuation", "Pi",
        "Initial_Punctuation", "Po", "Other_Punctuation", "Ps", "Open_Punctuation", "S", "Symbol", "Sc",
        "Currency_Symbol", "Sk", "Modifier_Symbol", "Sm", "Math_Symbol", "So", "Other_Symbol", "Z", "Separator", "Zl",
        "Line_Separator", "Zp", "Paragraph_Separator", "Zs", "Space_Separator",
    ]

    static let properties: Set<String> = [
        "ASCII", "ASCII_Hex_Digit", "AHex", "Alphabetic", "Alpha", "Any", "Assigned", "Bidi_Control", "Bidi_C",
        "Bidi_Mirrored", "Bidi_M", "Case_Ignorable", "CI", "Cased", "Changes_When_Casefolded", "CWCF",
        "Changes_When_Casemapped", "CWCM", "Changes_When_Lowercased", "CWL", "Changes_When_NFKC_Casefolded", "CWKCF",
        "Changes_When_Titlecased", "CWT", "Changes_When_Uppercased", "CWU", "Dash", "Default_Ignorable_Code_Point",
        "DI", "Deprecated", "Dep", "Diacritic", "Dia", "Emoji", "Emoji_Component", "EComp", "Emoji_Modifier", "EMod",
        "Emoji_Modifier_Base", "EBase", "Emoji_Presentation", "EPres", "Extended_Pictographic", "ExtPict", "Extender",
        "Ext", "Grapheme_Base", "Gr_Base", "Grapheme_Extend", "Gr_Ext", "Hex_Digit", "Hex", "ID_Continue", "IDC",
        "ID_Start", "IDS", "Ideographic", "Ideo", "Lowercase", "Lower", "Math", "Noncharacter_Code_Point", "NChar",
        "Pattern_Syntax", "Pat_Syn", "Pattern_White_Space", "Pat_WS", "Quotation_Mark", "QMark", "Radical",
        "Regional_Indicator", "RI", "Sentence_Terminal", "STerm", "Soft_Dotted", "SD", "Terminal_Punctuation", "Term",
        "Unified_Ideograph", "UIdeo", "Uppercase", "Upper", "Variation_Selector", "VS", "White_Space", "space",
        "XID_Continue", "XIDC", "XID_Start", "XIDS",
    ]
}
