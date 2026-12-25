/// How one character of highlighted code is drawn: the web's `tok-*` classes (ui/web styles/code.css).
struct NCodeInk: Hashable, Sendable {
    enum Tone: UInt8, CaseIterable, Sendable {
        case plain, keyword, constant, symbol, string, number, comment, type, function, property, meta, invalid
    }

    var tone = Tone.plain
    var bold = false
    var italic = false
    var underline = false

    static let plain = NCodeInk()
    static let keyword = NCodeInk(tone: .keyword)
    static let constant = NCodeInk(tone: .constant)
    static let symbol = NCodeInk(tone: .symbol)
    static let string = NCodeInk(tone: .string)
    static let number = NCodeInk(tone: .number)
    static let comment = NCodeInk(tone: .comment, italic: true)
    static let type = NCodeInk(tone: .type)
    static let function = NCodeInk(tone: .function)
    static let property = NCodeInk(tone: .property)
    static let meta = NCodeInk(tone: .meta)
    static let invalid = NCodeInk(tone: .invalid)
}

/// The languages code is colored in. Svelte is read as HTML, as on the web.
enum NCodeHighlight {
    static func inks(_ source: String, language: NCodeView.Language) -> [NCodeInk] {
        inks(source, of: language.code)
    }

    /// One ink per UTF-16 unit of `source`, whose lines end in "\n".
    static func inks(_ source: String, of language: NCodeLanguage) -> [NCodeInk] {
        let sheet = NCodeSheet(source)
        let all = 0..<sheet.text.count
        switch language {
        case .plain: break
        case .ts, .js: NCodeScript.paint(sheet, all, typed: language == .ts)
        case .html, .svelte: NCodeMarkup.paint(sheet, all, matching: true)
        case .css: NCodeStyles.paint(sheet, all)
        case .json: NCodeData.paint(sheet, all)
        case .md: NCodeMarkdown.paint(sheet, all)
        case .python: NCodePython.paint(sheet, all)
        case .rust: NCodeRust.paint(sheet, all)
        }
        return sheet.inks
    }
}

extension NCodeView.Language {
    var code: NCodeLanguage {
        switch self {
        case .svelte: .svelte
        case .html: .html
        case .ts: .ts
        case .js: .js
        case .md: .md
        case .plain: .plain
        }
    }
}

/// A text being colored: its UTF-16 units and the ink of each. A language colors a range of it, so one can sit inside
/// another (a script in a page).
final class NCodeSheet {
    let text: [UInt16]
    private(set) var inks: [NCodeInk]

    init(_ source: String) {
        text = Array(source.utf16)
        inks = Array(repeating: .plain, count: text.count)
    }

    func mark(_ range: Range<Int>, _ ink: NCodeInk) {
        change(range) { $0 = ink }
    }

    /// Changes the inks already there, such as making a heading's bold.
    func change(_ range: Range<Int>, _ edit: (inout NCodeInk) -> Void) {
        for index in range.clamped(to: 0..<inks.count) {
            edit(&inks[index])
        }
    }

    /// The unit at `index`, 0 outside the text.
    func unit(_ index: Int) -> UInt16 {
        text.indices.contains(index) ? text[index] : 0
    }

    func string(_ range: Range<Int>) -> String {
        String(decoding: text[range.clamped(to: 0..<text.count)], as: UTF16.self)
    }

    /// Whether `word` (ASCII) starts at `index` and ends by `end`.
    func has(_ word: String, at index: Int, before end: Int) -> Bool {
        var spot = index
        for unit in word.utf8 {
            if spot >= end || self.unit(spot) != UInt16(unit) {
                return false
            }
            spot += 1
        }
        return true
    }

    /// Where `word` (ASCII, not empty) first starts in `range`, or nil.
    func find(_ word: String, in range: Range<Int>) -> Int? {
        range.first { has(word, at: $0, before: range.upperBound) }
    }

    /// The first index from `start` whose unit fails `test`, at most `end`.
    func skip(from start: Int, to end: Int, while test: (UInt16) -> Bool) -> Int {
        var spot = start
        while spot < end, test(unit(spot)) {
            spot += 1
        }
        return spot
    }

    /// The end of a quoted text that starts at `start`: after the same quote, or at `end`. `escapes` skips the
    /// character after a backslash and stops at the end of the line.
    func quoteEnd(from start: Int, to end: Int, escapes: Bool) -> Int {
        let quote = unit(start)
        var spot = start + 1
        while spot < end {
            let unit = unit(spot)
            if unit == quote {
                return spot + 1
            }
            if escapes, unit == .newline {
                return spot
            }
            spot += escapes && unit == UInt16(ascii: "\\") ? 2 : 1
        }
        return end
    }
}

extension UInt16 {
    static let newline = UInt16(ascii: "\n")

    init(ascii scalar: Unicode.Scalar) {
        self = UInt16(truncatingIfNeeded: scalar.value)
    }

    var isDigit: Bool { self >= UInt16(ascii: "0") && self <= UInt16(ascii: "9") }

    var isLetter: Bool {
        let lower = self | 0x20
        return lower >= UInt16(ascii: "a") && lower <= UInt16(ascii: "z") && self < 0x80
    }

    /// Spaces, tabs and line ends, the no-break space included.
    var isSpace: Bool { self == 32 || (self >= 9 && self <= 13) || self == 0xA0 }

    /// A letter of a name in code: ASCII letters, `_` and everything past ASCII.
    var startsName: Bool { isLetter || self == UInt16(ascii: "_") || self > 0xA0 }
}
