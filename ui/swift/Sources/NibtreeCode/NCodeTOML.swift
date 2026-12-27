/// Colors TOML the way CodeMirror's legacy mode does on the web (`mode/toml.js`).
struct NCodeTOML: NCodeStreamMode {
    /// What ends the string that is open. It may go on over lines, also one that must not.
    private var quote: String?
    /// Left of the `=`.
    private var isKey = true
    private var arrayDepth = 0

    static func paint(_ sheet: NCodeSheet, _ range: Range<Int>) {
        paint(sheet, range, NCodeTOML())
    }

    mutating func token(_ stream: inout NCodeStream) -> NCodeStreamStyle {
        if quote == nil, stream.peek == "'" || stream.peek == "\"" {
            quote = ["'''", "\"\"\"", "'", "\""].first { stream.match($0) }
        }
        // A line that starts with a quote stays on the side that the line before ended on.
        if stream.isAtStart, quote == nil, arrayDepth == 0 {
            isKey = true
        }
        if let quote {
            return string(&stream, quote)
        }
        let letter = stream.peek
        if arrayDepth > 0, letter == "]" {
            stream.spot += 1
            arrayDepth -= 1
            return .punctuation
        }
        if isKey, letter == "[", stream.skip(to: "]") {
            stream.spot += 1
            _ = stream.eat("]")
            return .atom
        }
        if letter == "#" {
            stream.skipToEnd()
            return .comment
        }
        if stream.eatSpace() {
            return .plain
        }
        return isKey ? key(&stream) : value(&stream)
    }

    private mutating func string(_ stream: inout NCodeStream, _ quote: String) -> NCodeStreamStyle {
        while !stream.isAtEnd {
            if stream.match(quote) {
                self.quote = nil
                break
            }
            if stream.eat("\\") {
                _ = stream.next()
            } else {
                stream.spot += 1
                stream.eatWhile { $0 != "\\" && $0 != "\"" && $0 != "'" }
            }
        }
        return isKey ? .property : .string
    }

    private mutating func key(_ stream: inout NCodeStream) -> NCodeStreamStyle {
        if stream.eatWhile({ $0 != "=" && $0 != " " }) {
            return .property
        }
        stream.spot += 1
        isKey = false
        return .plain
    }

    private mutating func value(_ stream: inout NCodeStream) -> NCodeStreamStyle {
        if let stop = dateEnd(stream) {
            stream.spot = stop
            return .atom
        }
        if stream.match("true") || stream.match("false") {
            return .atom
        }
        if stream.eat("[") {
            arrayDepth += 1
            return .punctuation
        }
        let digits = stream.peek == "-" ? stream.spot + 1 : stream.spot
        let whole = stream.skip(from: digits, while: \.isDigit)
        guard whole > digits else {
            stream.spot += 1
            return .plain
        }
        stream.spot = whole
        if stream.peek == "." {
            let fraction = stream.skip(from: whole + 1, while: \.isDigit)
            stream.spot = fraction > whole + 1 ? fraction : whole
        }
        return .number
    }

    /// A date is one only with its `Z`.
    private func dateEnd(_ stream: NCodeStream) -> Int? {
        let year = stream.skip(from: stream.spot, while: \.isDigit)
        guard year - stream.spot >= 4 else {
            return nil
        }
        let stop = stream.skip(from: year) { $0.isDigit || $0 == "-" || $0 == ":" || $0 == "." || $0 == "T" }
        return stream.letter(stop) == "Z" ? stop + 1 : nil
    }
}
