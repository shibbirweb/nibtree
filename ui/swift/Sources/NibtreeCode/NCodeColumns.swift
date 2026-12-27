/// The columns of a line, by what people see as one letter and not by units (`countColumn` and `findColumn` of
/// `@codemirror/state`).
package enum NCodeColumns {
    /// The columns that some units take from the start of a line.
    package static func count(_ units: [UInt16], tabSize: Int) -> Int {
        String(decoding: units, as: UTF16.self).reduce(0) { after($0, $1, tabSize) }
    }

    /// The place of a column in a line; nil when the line is shorter. In the middle of a tab it is behind that.
    package static func place(_ column: Int, in line: [UInt16], tabSize: Int) -> Int? {
        var (place, now) = (0, 0)
        for character in String(decoding: line, as: UTF16.self) {
            if now >= column {
                return place
            }
            now = after(now, character, tabSize)
            place += character.utf16.count
        }
        return now >= column ? place : nil
    }

    private static func after(_ column: Int, _ character: Character, _ tabSize: Int) -> Int {
        character == "\t" ? column + tabSize - column % tabSize : column + 1
    }
}
