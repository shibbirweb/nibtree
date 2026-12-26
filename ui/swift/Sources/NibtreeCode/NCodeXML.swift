/// Colors XML the way CodeMirror does on the web, with a closing tag that closes nothing as an error.
struct NCodeXML {
    private let sheet: NCodeSheet
    private let end: Int
    private var spot: Int
    private var open: [String] = []

    static func paint(_ sheet: NCodeSheet, _ range: Range<Int>) {
        var page = NCodeXML(sheet: sheet, range: range)
        while page.spot < page.end {
            page.step()
        }
    }

    private init(sheet: NCodeSheet, range: Range<Int>) {
        self.sheet = sheet
        spot = range.lowerBound
        end = range.upperBound
    }

    private static func startsName(_ unit: UInt16) -> Bool {
        unit.isLetter || unit == UInt16(ascii: "_") || unit == UInt16(ascii: ":")
            || (unit >= 0xC0 && unit != 0xD7 && unit != 0xF7)
    }

    private static func isName(_ unit: UInt16) -> Bool {
        startsName(unit) || unit.isDigit || unit == UInt16(ascii: "-") || unit == UInt16(ascii: ".") || unit == 0xB7
    }

    private mutating func take(to stop: Int, _ ink: NCodeInk) {
        let stop = max(spot, min(stop, end))
        sheet.mark(spot..<stop, ink)
        spot = stop
    }

    private func through(_ closer: String, after count: Int) -> Int {
        sheet.find(closer, in: min(spot + count, end)..<end).map { $0 + closer.utf16.count } ?? end
    }

    private func has(_ word: String) -> Bool { sheet.has(word, at: spot, before: end) }

    private func nameEnd() -> Int {
        guard spot < end, Self.startsName(sheet.unit(spot)) else {
            return spot
        }
        return sheet.skip(from: spot, to: end, while: Self.isName)
    }

    private mutating func skipSpace() {
        spot = sheet.skip(from: spot, to: end) { $0.isSpace }
    }

    private mutating func step() {
        let unit = sheet.unit(spot)
        if unit == UInt16(ascii: "&") {
            entity(before: end)
        } else if unit != UInt16(ascii: "<") {
            spot += 1
        } else if has("<!--") {
            take(to: through("-->", after: 4), .comment)
        } else if has("<?") {
            take(to: through("?>", after: 2), .meta)
        } else if has("<![CDATA[") || has("<![cdata[") {
            take(to: through("]]>", after: 9), .string)
        } else if has("<!DOCTYPE") || has("<!doctype") {
            take(to: through(">", after: 9), .meta)
        } else if has("</") {
            closingTag()
        } else if has("<!") {
            spot += 2
        } else {
            openingTag()
        }
    }

    /// `&amp;`, `&#38;` or `&#x26;`.
    private mutating func entity(before limit: Int) {
        let start = spot
        spot += 1
        let isNumber = spot < limit && sheet.unit(spot) == UInt16(ascii: "#")
        var stop = isNumber ? spot + 1 : nameEnd()
        if isNumber {
            let isHex = stop < limit && sheet.unit(stop) == UInt16(ascii: "x")
            let first = isHex ? stop + 1 : stop
            stop = sheet.skip(from: first, to: limit) {
                $0.isDigit || (isHex && (UInt16(ascii: "a")...UInt16(ascii: "f")).contains($0 | 0x20))
            }
            stop = stop == first ? spot : stop
        }
        if stop > spot, stop < limit, sheet.unit(stop) == UInt16(ascii: ";") {
            sheet.mark(start..<stop + 1, .string)
            spot = stop + 1
        }
    }

    private mutating func closingTag() {
        spot += 2
        skipSpace()
        let stop = nameEnd()
        guard stop > spot else {
            return
        }
        let name = sheet.string(spot..<stop)
        if let index = open.lastIndex(of: name) {
            open.removeSubrange(index...)
            take(to: stop, .tag)
        } else {
            take(to: stop, .invalid)
        }
        skipSpace()
        if has(">") {
            spot += 1
        }
    }

    private mutating func openingTag() {
        spot += 1
        skipSpace()
        let stop = nameEnd()
        guard stop > spot else {
            return
        }
        let name = sheet.string(spot..<stop)
        take(to: stop, .tag)
        while spot < end {
            skipSpace()
            let unit = sheet.unit(spot)
            if has("/>") {
                spot += 2
                return
            }
            if unit == UInt16(ascii: ">") {
                spot += 1
                break
            }
            if unit == UInt16(ascii: "<") {
                break
            }
            attribute()
        }
        open.append(name)
    }

    /// `name = "value"`, or one unit that is none of it.
    private mutating func attribute() {
        let unit = sheet.unit(spot)
        let stop = nameEnd()
        if stop > spot {
            take(to: stop, .attribute)
        } else if unit == UInt16(ascii: "=") {
            take(to: spot + 1, .symbol)
            // A value without quotes is an error, which the web then reads as the name of a tag.
            skipSpace()
            take(to: nameEnd(), .tag)
        } else if unit == UInt16(ascii: "\"") || unit == UInt16(ascii: "'") {
            take(to: sheet.quoteEnd(from: spot, to: end, escapes: false), .string)
        } else if spot < end {
            spot += 1
        }
    }
}
