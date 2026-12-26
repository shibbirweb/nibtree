/// Colors JSON the way CodeMirror does on the web.
enum NCodeData {
    private static let quote = UInt16(ascii: "\"")

    static func paint(_ sheet: NCodeSheet, _ range: Range<Int>) {
        let end = range.upperBound
        var spot = range.lowerBound
        while spot < end {
            let unit = sheet.unit(spot)
            var stop = spot + 1
            if unit == quote {
                stop = sheet.quoteEnd(from: spot, to: end, escapes: true)
                // A string without its end is no string yet.
                if stop > spot + 1, sheet.unit(stop - 1) == quote {
                    let next = sheet.skip(from: stop, to: end) { $0.isSpace }
                    let isKey = next < end && sheet.unit(next) == UInt16(ascii: ":")
                    sheet.mark(spot..<stop, isKey ? .property : .string)
                }
            } else if unit.isDigit || (unit == UInt16(ascii: "-") && sheet.unit(stop).isDigit) {
                stop = numberEnd(sheet, from: stop, to: end)
                sheet.mark(spot..<stop, .number)
            } else if unit.isLetter {
                stop = sheet.skip(from: spot, to: end) { $0.isLetter }
                switch sheet.string(spot..<stop) {
                case "true", "false": sheet.mark(spot..<stop, .constant)
                case "null": sheet.mark(spot..<stop, .keyword)
                default: break
                }
            }
            spot = stop
        }
    }

    private static func numberEnd(_ sheet: NCodeSheet, from start: Int, to end: Int) -> Int {
        let exponent = UInt16(ascii: "e")
        var spot = start
        while spot < end {
            let unit = sheet.unit(spot)
            let isSign = unit == UInt16(ascii: "+") || unit == UInt16(ascii: "-")
            guard unit.isDigit || unit == UInt16(ascii: ".") || unit | 0x20 == exponent
                || (isSign && sheet.unit(spot - 1) | 0x20 == exponent)
            else {
                return spot
            }
            spot += 1
        }
        return end
    }
}
