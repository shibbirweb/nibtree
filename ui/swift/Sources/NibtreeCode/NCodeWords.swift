/// Which units are a word, CodeMirror's `wordAt`: letters and digits of any script, `_`, and what a language adds.
package struct NCodeWords: Sendable {
    /// More signs that are part of a word, such as `$` in PHP.
    private let extra: Set<UInt32>

    package init(_ language: NCodeLanguage) {
        let signs: String.UnicodeScalarView =
            switch language {
            case .ts, .tsx, .js, .php: "$".unicodeScalars
            case .css: "-".unicodeScalars
            case .html, .svelte: "-_".unicodeScalars
            default: "".unicodeScalars
            }
        extra = Set(signs.map(\.value))
    }

    private func isWord(_ scalar: Unicode.Scalar) -> Bool {
        if scalar.value < 0x80 {
            let unit = UInt16(scalar.value)
            return unit.isLetter || unit.isDigit || scalar == "_" || extra.contains(scalar.value)
        }
        switch scalar.properties.generalCategory {
        case .decimalNumber, .letterNumber, .otherNumber: return true
        default: return scalar.properties.isAlphabetic
        }
    }

    /// The scalar that ends before a place, and where it starts.
    private func before(_ place: Int, _ text: [UInt16]) -> (scalar: Unicode.Scalar, start: Int) {
        let unit = text[place - 1]
        if UTF16.isTrailSurrogate(unit), place > 1, UTF16.isLeadSurrogate(text[place - 2]) {
            return (UTF16.decode(UTF16.EncodedScalar([text[place - 2], unit])), place - 2)
        }
        return (Unicode.Scalar(unit) ?? "\u{FFFD}", place - 1)
    }

    private func after(_ place: Int, _ text: [UInt16]) -> (scalar: Unicode.Scalar, end: Int) {
        let unit = text[place]
        if UTF16.isLeadSurrogate(unit), place + 1 < text.count, UTF16.isTrailSurrogate(text[place + 1]) {
            return (UTF16.decode(UTF16.EncodedScalar([unit, text[place + 1]])), place + 2)
        }
        return (Unicode.Scalar(unit) ?? "\u{FFFD}", place + 1)
    }

    /// The word around a place, also one that only touches it; nil between two signs. An accent of its own belongs to
    /// the letter before it.
    package func word(at place: Int, in text: [UInt16]) -> Range<Int>? {
        var (start, stop) = (place, place)
        while start > 0 {
            var (scalar, spot) = before(start, text)
            var isPart = isWord(scalar)
            while !isPart, scalar.properties.isGraphemeExtend, spot > 0 {
                (scalar, spot) = before(spot, text)
                isPart = isWord(scalar)
            }
            guard isPart else {
                break
            }
            start = spot
        }
        while stop < text.count {
            let (scalar, end) = after(stop, text)
            guard isWord(scalar) || (stop > start && scalar.properties.isGraphemeExtend) else {
                break
            }
            stop = end
        }
        return start == stop ? nil : start..<stop
    }
}
