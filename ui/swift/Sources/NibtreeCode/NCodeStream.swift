/// One line being read from left to right, as CodeMirror's `StringStream`. Places are those of the whole text.
struct NCodeStream {
    let sheet: NCodeSheet
    let begin: Int
    let end: Int
    /// Where the line's first unit is that is no space.
    let indentEnd: Int
    /// Where the token under way starts.
    fileprivate(set) var start: Int
    var spot: Int

    fileprivate init(_ sheet: NCodeSheet, _ line: Range<Int>) {
        self.sheet = sheet
        begin = line.lowerBound
        end = line.upperBound
        start = begin
        spot = begin
        indentEnd = sheet.skip(from: begin, to: end) { NCodeLetter($0).isSpace }
    }

    var isAtStart: Bool { spot == begin }
    var isAtEnd: Bool { spot >= end }
    var peek: NCodeLetter? { spot < end ? NCodeLetter(sheet.text[spot]) : nil }
    var current: String { sheet.string(start..<spot) }

    /// The column the line's text starts at, with tabs of four.
    var indentation: Int {
        (begin..<indentEnd).reduce(0) { column, index in
            sheet.unit(index) == 9 ? column + 4 - column % 4 : column + 1
        }
    }

    mutating func next() -> NCodeLetter? {
        guard let letter = peek else {
            return nil
        }
        spot += 1
        return letter
    }

    mutating func eat(_ letter: NCodeLetter) -> Bool {
        eat { $0 == letter }
    }

    mutating func eat(_ test: (NCodeLetter) -> Bool) -> Bool {
        guard let letter = peek, test(letter) else {
            return false
        }
        spot += 1
        return true
    }

    @discardableResult
    mutating func eatWhile(_ test: (NCodeLetter) -> Bool) -> Bool {
        let from = spot
        spot = skip(from: spot, while: test)
        return spot > from
    }

    @discardableResult
    mutating func eatSpace() -> Bool {
        eatWhile(\.isSpace)
    }

    mutating func skipToEnd() {
        spot = end
    }

    /// To right before `letter`, when the line has one.
    mutating func skip(to letter: NCodeLetter) -> Bool {
        let found = skip(from: spot) { $0 != letter }
        guard found < end else {
            return false
        }
        spot = found
        return true
    }

    /// Whether `word` (ASCII) comes now.
    func has(_ word: String) -> Bool {
        sheet.has(word, at: spot, before: end)
    }

    mutating func match(_ word: String) -> Bool {
        guard has(word) else {
            return false
        }
        spot += word.utf8.count
        return true
    }

    /// The first place from `place` whose letter fails `test`, or the line's end: a part of a pattern.
    func skip(from place: Int, while test: (NCodeLetter) -> Bool) -> Int {
        sheet.skip(from: place, to: end) { test(NCodeLetter($0)) }
    }

    /// The letter at `place`, nil outside the line.
    func letter(_ place: Int) -> NCodeLetter? {
        place >= begin && place < end ? NCodeLetter(sheet.text[place]) : nil
    }
}

/// A UTF-16 unit that compares with letters in code. JavaScript's patterns see units too.
struct NCodeLetter: Equatable, ExpressibleByUnicodeScalarLiteral {
    let unit: UInt16

    init(_ unit: UInt16) {
        self.unit = unit
    }

    init(unicodeScalarLiteral scalar: Unicode.Scalar) {
        unit = UInt16(ascii: scalar)
    }

    var isDigit: Bool { unit.isDigit }
    var isLetter: Bool { unit.isLetter }
    var isUpper: Bool { isLetter && unit & 0x20 == 0 }

    /// `\w`
    var isWord: Bool { isDigit || isLetter || self == "_" }

    /// `[\w\xa1-\uffff]`
    var isName: Bool { isWord || unit > 0xA0 }

    /// `[\da-fA-F]`
    var isHex: Bool {
        let lower = unit | 0x20
        return isDigit || (isLetter && lower <= UInt16(ascii: "f"))
    }

    var isOctal: Bool { isDigit && unit < UInt16(ascii: "8") }

    /// `\s`
    var isSpace: Bool {
        if unit < 0x1680 {
            return unit.isSpace
        }
        switch unit {
        case 0x1680, 0x2000...0x200A, 0x2028, 0x2029, 0x202F, 0x205F, 0x3000, 0xFEFF: return true
        default: return false
        }
    }

    /// Whether it is `letter`, small or large.
    func isEither(_ letter: NCodeLetter) -> Bool {
        isLetter && unit | 0x20 == letter.unit
    }
}

/// What a mode calls a token.
enum NCodeStreamStyle {
    case plain, keyword, atom, string, number, comment, type, definition, property, attribute, tag, meta, mistake
    case symbol
    /// These have no color of their own, but a mode tells them from code without a name.
    case variable, punctuation, special

    /// `defaultTable` of the web's stream parser, then the classes of `code-inks.ts`.
    var ink: NCodeInk {
        switch self {
        case .plain, .variable, .punctuation, .special: .plain
        case .keyword: .keyword
        case .atom: .constant
        case .string: .string
        case .number: .number
        case .comment: .comment
        case .type: .type
        case .definition: .function
        case .property: .property
        case .attribute: .attribute
        case .tag: .tag
        case .meta: .meta
        case .mistake: .invalid
        case .symbol: .symbol
        }
    }
}

/// A language read token by token, as CodeMirror's legacy modes: its state goes from line to line. None of the ported
/// ones listens to empty lines, so nobody is told about them.
protocol NCodeStreamMode {
    /// Reads a token. One that did not move is called again, as it may have changed its state.
    mutating func token(_ stream: inout NCodeStream) -> NCodeStreamStyle
}

extension NCodeStreamMode {
    /// Colors `range`, line by line.
    static func paint(_ sheet: NCodeSheet, _ range: Range<Int>, _ mode: Self) {
        var mode = mode
        var begin = range.lowerBound
        while begin < range.upperBound {
            let end = sheet.skip(from: begin, to: range.upperBound) { $0 != .newline }
            var stream = NCodeStream(sheet, begin..<end)
            // The web leaves the rest of a very long line without colors.
            while !stream.isAtEnd, stream.start - begin <= 10_000 {
                let ink = mode.read(&stream).ink
                if ink != .plain {
                    sheet.mark(stream.start..<stream.spot, ink)
                }
            }
            begin = end + 1
        }
    }

    private mutating func read(_ stream: inout NCodeStream) -> NCodeStreamStyle {
        stream.start = stream.spot
        for _ in 0..<10 {
            let style = token(&stream)
            if stream.spot > stream.start {
                return style
            }
        }
        // The web gives up here.
        stream.spot = stream.start + 1
        return .plain
    }
}
