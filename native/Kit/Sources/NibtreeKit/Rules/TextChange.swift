/// An edit of a text: the units from `from` to `to` give way to `insert`. Places count in UTF-16 units, as the text
/// view does.
public struct TextChange: Hashable, Sendable {
    public var from: Int
    public var to: Int
    public var insert: String

    public init(from: Int, to: Int, insert: String) {
        self.from = from
        self.to = to
        self.insert = insert
    }

    /// Where a place in the text is after these changes, which are in the order of the text. A place in what went away
    /// is at its start, and one where something was put in stays before it, as CodeMirror moves a caret.
    public static func moved(_ place: Int, by changes: [TextChange]) -> Int {
        var shift = 0
        for change in changes {
            if place <= change.from {
                break
            }
            if place < change.to {
                return change.from + shift
            }
            shift += change.insert.utf16.count - (change.to - change.from)
        }
        return place + shift
    }

    /// The text after these changes, which are in the order of the text.
    static func applied(_ changes: [TextChange], to text: String) -> String {
        let units = Array(text.utf16)
        var (result, start) = ([UInt16](), 0)
        for change in changes {
            result += units[start..<change.from]
            result += Array(change.insert.utf16)
            start = change.to
        }
        result += units[start...]
        return String(decoding: result, as: UTF16.self)
    }
}

/// The smallest edit that turns the text on the screen into the one on disk (`src/lib/editor/reloadChange.ts`), so that
/// a file another app changed is read again without moving the caret or the view.
public enum ReloadChange {
    /// Nil when nothing changed.
    public static func between(_ previous: String, _ next: String) -> TextChange? {
        let (old, new) = (Array(previous.utf16), Array(next.utf16))
        guard old != new else {
            return nil
        }
        let shorter = min(old.count, new.count)
        var start = 0
        while start < shorter, old[start] == new[start] {
            start += 1
        }
        var end = 0
        while end < shorter - start, old[old.count - 1 - end] == new[new.count - 1 - end] {
            end += 1
        }
        // Never between the two units of one character, which would leave each half alone in a string.
        if start > 0, UTF16.isLeadSurrogate(old[start - 1]) {
            start -= 1
        }
        if end > 0, UTF16.isTrailSurrogate(old[old.count - end]) {
            end -= 1
        }
        return TextChange(
            from: start, to: old.count - end, insert: String(decoding: new[start..<(new.count - end)], as: UTF16.self))
    }
}

/// Texts as an editor holds them.
public enum EditorLines {
    private static let carriageReturn = UInt8(ascii: "\r")

    /// With "\n" at the end of every line. A "\r" alone ends a line too, as in the current app's editor.
    public static func normalized(_ text: String) -> String {
        guard text.utf8.contains(carriageReturn) else {
            return text
        }
        var bytes: [UInt8] = []
        bytes.reserveCapacity(text.utf8.count)
        var isAfterReturn = false
        for byte in text.utf8 {
            if byte == carriageReturn {
                bytes.append(UInt8(ascii: "\n"))
            } else if byte != UInt8(ascii: "\n") || !isAfterReturn {
                bytes.append(byte)
            }
            isAfterReturn = byte == carriageReturn
        }
        return String(decoding: bytes, as: UTF8.self)
    }

    /// A text in a few characters, the same at every start: its size and an FNV-1a hash. Two texts with one mark are
    /// the same for all that matters here.
    static func mark(of text: String) -> String {
        var hash: UInt64 = 0xcbf2_9ce4_8422_2325
        for byte in text.utf8 {
            hash = (hash ^ UInt64(byte)) &* 0x100_0000_01b3
        }
        return "\(text.utf8.count)-\(String(hash, radix: 16))"
    }

    /// How many lines a text has, an empty one after the last "\n" too.
    static func count(in text: String) -> Int {
        text.utf8.reduce(1) { $1 == UInt8(ascii: "\n") ? $0 + 1 : $0 }
    }

    /// The line and column of a place, both from 1.
    static func place(of offset: Int, in units: [UInt16]) -> (line: Int, column: Int) {
        var (line, start) = (1, 0)
        for (index, unit) in units.prefix(offset).enumerated() where unit == UInt16(ascii: "\n") {
            (line, start) = (line + 1, index + 1)
        }
        return (line, min(offset, units.count) - start + 1)
    }

    /// Byte by byte: a `String` takes two spellings of an accent for the same, but a file with the other one differs.
    static func isSame(_ first: String, _ second: String) -> Bool {
        guard first.utf8.count == second.utf8.count else {
            return false
        }
        let isSame = first.utf8.withContiguousStorageIfAvailable { one in
            second.utf8.withContiguousStorageIfAvailable { other in one.elementsEqual(other) }
        }
        return (isSame ?? nil) ?? first.utf8.elementsEqual(second.utf8)
    }
}

extension UInt16 {
    /// The unit of an ASCII character, as `UInt8` has it.
    init(ascii character: Unicode.Scalar) {
        self.init(UInt8(ascii: character))
    }
}
