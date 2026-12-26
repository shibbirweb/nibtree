/// A text being colored: its UTF-16 units and the ink of each. A language colors a range of it, so one can sit inside
/// another (a script in a page).
package final class NCodeSheet {
    package let text: [UInt16]
    package private(set) var inks: [NCodeInk]

    package init(_ source: String) {
        text = Array(source.utf16)
        inks = Array(repeating: .plain, count: text.count)
    }

    package func mark(_ range: Range<Int>, _ ink: NCodeInk) {
        change(range) { $0 = ink }
    }

    /// Changes the inks already there, such as making a heading's bold.
    package func change(_ range: Range<Int>, _ edit: (inout NCodeInk) -> Void) {
        for index in range.clamped(to: 0..<inks.count) {
            edit(&inks[index])
        }
    }

    /// The unit at `index`, 0 outside the text.
    package func unit(_ index: Int) -> UInt16 {
        text.indices.contains(index) ? text[index] : 0
    }

    package func string(_ range: Range<Int>) -> String {
        String(decoding: text[range.clamped(to: 0..<text.count)], as: UTF16.self)
    }

    /// Whether `word` (ASCII) starts at `index` and ends by `end`.
    package func has(_ word: String, at index: Int, before end: Int) -> Bool {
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
    package func find(_ word: String, in range: Range<Int>) -> Int? {
        range.first { has(word, at: $0, before: range.upperBound) }
    }

    /// The first index from `start` whose unit fails `test`, at most `end`.
    package func skip(from start: Int, to end: Int, while test: (UInt16) -> Bool) -> Int {
        var spot = start
        while spot < end, test(unit(spot)) {
            spot += 1
        }
        return spot
    }

    /// The end of a quoted text that starts at `start`: after the same quote, or at `end`. `escapes` skips the
    /// character after a backslash and stops at the end of the line.
    package func quoteEnd(from start: Int, to end: Int, escapes: Bool) -> Int {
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
    package static let newline = UInt16(ascii: "\n")

    package init(ascii scalar: Unicode.Scalar) {
        self = UInt16(truncatingIfNeeded: scalar.value)
    }

    package var isDigit: Bool { self >= UInt16(ascii: "0") && self <= UInt16(ascii: "9") }

    package var isLetter: Bool {
        let lower = self | 0x20
        return lower >= UInt16(ascii: "a") && lower <= UInt16(ascii: "z") && self < 0x80
    }

    /// Spaces, tabs and line ends, the no-break space included.
    package var isSpace: Bool { self == 32 || (self >= 9 && self <= 13) || self == 0xA0 }

    /// A letter of a name in code: ASCII letters, `_` and everything past ASCII.
    package var startsName: Bool { isLetter || self == UInt16(ascii: "_") || self > 0xA0 }
}
