import CoreGraphics

/// Where an editor's long line goes on in the next row, as WebKit does it with CodeMirror's `white-space: break-spaces`
/// and `overflow-wrap: anywhere`.
enum NCodeWrap {
    private static let hyphen = UInt16(ascii: "-")

    /// Whether a row may end before the unit at `index`. Every space keeps its own width, so a row may end after each.
    static func breaks(_ units: [UInt16], before index: Int) -> Bool {
        guard index > 0, index < units.count else {
            return false
        }
        let (last, next) = (units[index - 1], units[index])
        if last == 32 || last == 9 {
            return true
        }
        if last == hyphen {
            // Not before a number's digits, whose hyphen may be a minus.
            let isJoined = index > 1 && (units[index - 2].isLetter || units[index - 2].isDigit)
            return next.isLetter || (next.isDigit && isJoined)
        }
        if last == UInt16(ascii: "?") {
            return next.isLetter || next.isDigit
        }
        return (isIdeograph(last) && next != 32) || (isIdeograph(next) && last != 32)
    }

    /// Chinese and Japanese break between any two characters.
    private static func isIdeograph(_ unit: UInt16) -> Bool {
        (0x3040...0x30FF).contains(unit) || (0x3400...0x9FFF).contains(unit)
    }

    /// The rows of one line, by its units. `offsets` has where each unit starts and where the last one ends.
    static func rows(_ units: [UInt16], offsets: [CGFloat], width: CGFloat) -> [Range<Int>] {
        var rows: [Range<Int>] = []
        var (start, index) = (0, 0)
        var chance: Int?
        while index < units.count {
            if index > start, breaks(units, before: index) {
                chance = index
            }
            if index > start, offsets[index + 1] - offsets[start] > width + 1 / 64 {
                var stop = chance ?? index
                // Never between the two halves of one character.
                if chance == nil, units[index] & 0xFC00 == 0xDC00, index - 1 > start {
                    stop = index - 1
                }
                rows.append(start..<stop)
                (start, index, chance) = (stop, stop, nil)
            } else {
                index += 1
            }
        }
        rows.append(start..<units.count)
        return rows
    }
}
