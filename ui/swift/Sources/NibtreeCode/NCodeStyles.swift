/// Colors CSS the way CodeMirror does on the web, for the `<style>` of a page.
struct NCodeStyles {
    private let sheet: NCodeSheet
    private let end: Int
    private var spot: Int
    /// Inside `@keyframes`, where `from` and `to` are keywords rather than tags.
    private var keyframes = false

    /// `declarations`: the range is an attribute's value, not a style sheet.
    static func paint(_ sheet: NCodeSheet, _ range: Range<Int>, declarations: Bool = false) {
        var styles = NCodeStyles(sheet: sheet, range: range)
        if declarations {
            styles.values(to: range.upperBound, declares: true)
            return
        }
        while styles.spot < styles.end {
            styles.item()
        }
    }

    private init(sheet: NCodeSheet, range: Range<Int>) {
        self.sheet = sheet
        spot = range.lowerBound
        end = range.upperBound
    }

    private mutating func take(to stop: Int, _ ink: NCodeInk = .plain) {
        let stop = max(spot + 1, min(stop, end))
        if ink != .plain {
            sheet.mark(spot..<stop, ink)
        }
        spot = stop
    }

    /// One rule's selector, one at-rule's start, one declaration or one brace.
    private mutating func item() {
        let unit = sheet.unit(spot)
        if unit.isSpace || unit == UInt16(ascii: ";") {
            spot += 1
        } else if unit == UInt16(ascii: "}") {
            spot += 1
            // Its frames end with a brace of their own right before this one, or before the next frame.
            keyframes = keyframes && !closesFrames
        } else if unit == UInt16(ascii: "{") {
            spot += 1
        } else if sheet.has("/*", at: spot, before: end) {
            comment()
        } else if unit == UInt16(ascii: "@") {
            atRule()
        } else {
            let stop = pieceEnd()
            if (stop < end && sheet.unit(stop) == UInt16(ascii: "{")) || !hasValue(before: stop) {
                selector(to: stop)
            } else {
                values(to: stop, declares: true)
            }
        }
    }

    /// Whether only space sits between here and the brace that ends the `@keyframes` block.
    private var closesFrames: Bool {
        let next = sheet.skip(from: spot, to: end) { $0.isSpace }
        return next >= end || sheet.unit(next) == UInt16(ascii: "}")
    }

    private mutating func comment() {
        let inside = min(spot + 2, end)..<end
        take(to: sheet.find("*/", in: inside).map { $0 + 2 } ?? end, .comment)
    }

    /// Where the piece at hand ends: at a brace or a semicolon outside strings, comments and parentheses.
    private func pieceEnd() -> Int {
        var stop = spot
        var depth = 0
        while stop < end {
            let unit = sheet.unit(stop)
            switch unit {
            case UInt16(ascii: "\""), UInt16(ascii: "'"):
                stop = sheet.quoteEnd(from: stop, to: end, escapes: true)
                continue
            case UInt16(ascii: "/") where sheet.has("/*", at: stop, before: end):
                let inside = min(stop + 2, end)..<end
                stop = sheet.find("*/", in: inside).map { $0 + 2 } ?? end
                continue
            case UInt16(ascii: "("): depth += 1
            case UInt16(ascii: ")"): depth = max(0, depth - 1)
            case UInt16(ascii: ";") where depth == 0: return stop
            case UInt16(ascii: "{"), UInt16(ascii: "}"): return stop
            default: break
            }
            stop += 1
        }
        return end
    }

    /// Whether the piece at hand is `name: value`. Without both the web reads names as the tags of a selector.
    private func hasValue(before stop: Int) -> Bool {
        guard let colon = sheet.find(":", in: spot..<stop) else {
            return false
        }
        return sheet.skip(from: colon + 1, to: stop) { $0.isSpace } < stop
    }

    private func isName(_ unit: UInt16) -> Bool {
        unit.startsName || unit.isDigit || unit == UInt16(ascii: "-")
    }

    private func nameEnd(_ start: Int) -> Int {
        sheet.skip(from: start, to: end) { isName($0) }
    }

    // MARK: At-rules

    private mutating func atRule() {
        let nameStop = max(nameEnd(spot + 1), spot + 1)
        let name = sheet.string(spot + 1..<nameStop)
        take(to: nameStop, .keyword)
        let stop = pieceEnd()
        if name.hasSuffix("keyframes") {
            keyframes = true
            while spot < stop {
                let named = isName(sheet.unit(spot))
                take(to: named ? nameEnd(spot) : spot + 1, named ? .property : .plain)
            }
        } else if name == "import" || name == "charset" || name == "namespace" {
            values(to: stop, declares: false)
            // The kind of screen a style sheet is for.
            if name == "import", let word = lastWord(before: stop) {
                sheet.mark(word, .keyword)
            }
        } else {
            query(to: stop)
        }
    }

    /// The word that ends an `@import`.
    private func lastWord(before stop: Int) -> Range<Int>? {
        var start = stop
        while start > 0, isName(sheet.unit(start - 1)) {
            start -= 1
        }
        return start < stop && sheet.unit(start - 1).isSpace ? start..<stop : nil
    }

    /// `screen and (min-width: 600px)`.
    private mutating func query(to stop: Int) {
        while spot < stop {
            let unit = sheet.unit(spot)
            if unit == UInt16(ascii: "(") {
                spot += 1
                spot = sheet.skip(from: spot, to: stop) { $0.isSpace }
                if spot < stop, sheet.unit(spot).startsName {
                    take(to: nameEnd(spot), .property)
                    let value = sheet.skip(from: spot, to: stop) { $0.isSpace || $0 == UInt16(ascii: ":") }
                    if value < stop, sheet.unit(value).startsName {
                        spot = value
                        take(to: nameEnd(spot), .constant)
                    }
                }
            } else if unit.startsName {
                let nameStop = nameEnd(spot)
                let name = sheet.string(spot..<nameStop)
                take(to: nameStop, name == "and" || name == "or" ? .symbol : .keyword)
            } else {
                value()
            }
        }
    }

    // MARK: Selectors

    private mutating func selector(to stop: Int) {
        while spot < stop {
            let unit = sheet.unit(spot)
            switch unit {
            case UInt16(ascii: "."), UInt16(ascii: ":"):
                spot = sheet.skip(from: spot, to: stop) { $0 == unit }
                if spot < stop, isName(sheet.unit(spot)) {
                    take(to: nameEnd(spot), .type)
                }
            case UInt16(ascii: "#"):
                take(to: nameEnd(spot + 1), .property)
            case UInt16(ascii: "*"), UInt16(ascii: "&"), UInt16(ascii: ">"):
                take(to: spot + 1, .symbol)
            case UInt16(ascii: "+"):
                // A sum, as in `2n + 1`; between two names it has no color.
                let next = sheet.skip(from: spot + 1, to: stop) { $0.isSpace }
                take(to: spot + 1, sheet.unit(next).isDigit ? .symbol : .plain)
            case UInt16(ascii: "["):
                attribute(to: stop)
            case UInt16(ascii: "/") where sheet.has("/*", at: spot, before: stop):
                comment()
            case UInt16(ascii: "\""), UInt16(ascii: "'"):
                take(to: sheet.quoteEnd(from: spot, to: stop, escapes: true), .string)
            default:
                if unit.isDigit {
                    number()
                } else if isName(unit) {
                    take(to: nameEnd(spot), keyframes ? .keyword : .tag)
                } else {
                    spot += 1
                }
            }
        }
    }

    /// `[type="text"]`.
    private mutating func attribute(to stop: Int) {
        spot += 1
        var named = false
        while spot < stop, sheet.unit(spot) != UInt16(ascii: "]") {
            let unit = sheet.unit(spot)
            if unit == UInt16(ascii: "\"") || unit == UInt16(ascii: "'") {
                take(to: sheet.quoteEnd(from: spot, to: stop, escapes: true), .string)
            } else if isName(unit) {
                take(to: nameEnd(spot), named ? .constant : .attribute)
                named = true
            } else {
                take(to: spot + 1, unit.isSpace ? .plain : .symbol)
            }
        }
    }

    // MARK: Values

    /// Declarations (`name: value; ...`), or an at-rule's values.
    private mutating func values(to stop: Int, declares: Bool) {
        var naming = declares
        while spot < stop {
            let unit = sheet.unit(spot)
            if naming, isName(unit) {
                let custom = sheet.has("--", at: spot, before: stop)
                take(to: nameEnd(spot), custom ? .plain : .property)
                naming = false
            } else {
                value()
                naming = naming || (declares && unit == UInt16(ascii: ";"))
            }
        }
    }

    private mutating func value() {
        let unit = sheet.unit(spot)
        let next = sheet.unit(spot + 1)
        let signed = unit == UInt16(ascii: "-") || unit == UInt16(ascii: "+") || unit == UInt16(ascii: ".")
        if unit.isDigit || (signed && (next.isDigit || next == UInt16(ascii: "."))) {
            number()
        } else if unit == UInt16(ascii: "\"") || unit == UInt16(ascii: "'") {
            let close = sheet.quoteEnd(from: spot, to: end, escapes: true)
            let isClosed = close > spot + 1 && sheet.unit(close - 1) == unit
            take(to: isClosed ? close : spot + 1, isClosed ? .string : .plain)
        } else if sheet.has("/*", at: spot, before: end) {
            comment()
        } else if unit == UInt16(ascii: "#") {
            take(to: nameEnd(spot + 1), .string)
        } else if sheet.has("!important", at: spot, before: end) {
            take(to: spot + 10, .keyword)
        } else if sheet.has("--", at: spot, before: end) {
            take(to: nameEnd(spot))
        } else if unit.startsName || (unit == UInt16(ascii: "-") && next.startsName) {
            word()
        } else {
            let sign = [UInt16(ascii: "+"), UInt16(ascii: "-"), UInt16(ascii: "*"), UInt16(ascii: "/")].contains(unit)
            take(to: spot + 1, sign ? .symbol : .plain)
        }
    }

    /// A value's word, or a function's name before its parenthesis; `url()` holds bare text.
    private mutating func word() {
        let stop = nameEnd(spot)
        guard stop < end, sheet.unit(stop) == UInt16(ascii: "(") else {
            take(to: stop, .constant)
            return
        }
        let address = sheet.string(spot..<stop) == "url"
        take(to: stop, address ? .constant : .keyword)
        let inside = sheet.skip(from: stop + 1, to: end) { $0.isSpace }
        let first = sheet.unit(inside)
        if address, inside < end, first != UInt16(ascii: "\""), first != UInt16(ascii: "'") {
            spot = inside
            let close = sheet.skip(from: inside, to: end) { $0 != UInt16(ascii: ")") }
            if close > inside {
                take(to: close, .string)
            }
        }
    }

    /// A number, then its unit in a color of its own.
    private mutating func number() {
        var stop = spot + 1
        while stop < end, sheet.unit(stop).isDigit || sheet.unit(stop) == UInt16(ascii: ".") {
            stop += 1
        }
        take(to: stop, .number)
        if spot < end, sheet.unit(spot) == UInt16(ascii: "%") {
            take(to: spot + 1, .keyword)
        } else if spot < end, sheet.unit(spot).isLetter {
            take(to: sheet.skip(from: spot, to: end) { $0.isLetter }, .keyword)
        }
    }
}
