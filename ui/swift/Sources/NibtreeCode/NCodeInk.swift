/// How one character of highlighted code is drawn: the web's `tok-*` classes (ui/web styles/code.css).
package struct NCodeInk: Hashable, Sendable {
    package enum Tone: UInt8, CaseIterable, Sendable {
        case plain, keyword, constant, symbol, string, number, comment, type, function, property, meta, invalid
        /// The names of markup, which the themes color apart from types and properties.
        case tag, attribute
    }

    package var tone: Tone
    package var bold: Bool
    package var italic: Bool
    package var underline: Bool

    package init(tone: Tone = .plain, bold: Bool = false, italic: Bool = false, underline: Bool = false) {
        self.tone = tone
        self.bold = bold
        self.italic = italic
        self.underline = underline
    }

    package static let plain = NCodeInk()
    package static let keyword = NCodeInk(tone: .keyword)
    package static let constant = NCodeInk(tone: .constant)
    package static let symbol = NCodeInk(tone: .symbol)
    package static let string = NCodeInk(tone: .string)
    package static let number = NCodeInk(tone: .number)
    package static let comment = NCodeInk(tone: .comment, italic: true)
    package static let type = NCodeInk(tone: .type)
    package static let function = NCodeInk(tone: .function)
    package static let property = NCodeInk(tone: .property)
    package static let meta = NCodeInk(tone: .meta)
    package static let invalid = NCodeInk(tone: .invalid)
    package static let tag = NCodeInk(tone: .tag)
    package static let attribute = NCodeInk(tone: .attribute)
}
