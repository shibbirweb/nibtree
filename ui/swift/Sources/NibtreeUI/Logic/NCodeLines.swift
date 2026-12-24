/// A plain text block's lines, as `white-space: pre` shows them.
enum NCodeLines {
    private static let newline = UInt8(ascii: "\n")
    private static let carriageReturn = UInt8(ascii: "\r")

    /// The text cut at its newlines (Windows ones too) with its tabs filled in. A last newline adds no line, and an
    /// empty text has none. Read as bytes, since Swift sees "\r\n" as one character that is not a newline.
    static func split(_ text: String, tabSize: Int) -> [String] {
        if text.isEmpty {
            return []
        }
        var lines = text.utf8.split(separator: newline, omittingEmptySubsequences: false).map { bytes in
            let line = String(decoding: bytes.last == carriageReturn ? bytes.dropLast() : bytes, as: UTF8.self)
            return expandTabs(line, tabSize: tabSize)
        }
        if lines.count > 1, lines.last == "" {
            lines.removeLast()
        }
        return lines
    }

    /// The text cut at every kind of newline as CodeMirror cuts it, tabs filled in: a last newline does start a line,
    /// and an empty text is one empty line.
    static func editor(_ text: String, tabSize: Int) -> [String] {
        var lines: [String] = []
        var line: [UInt8] = []
        var afterReturn = false
        for byte in text.utf8 {
            if byte == newline, afterReturn {
                afterReturn = false
                continue
            }
            afterReturn = byte == carriageReturn
            if byte == newline || byte == carriageReturn {
                lines.append(expandTabs(String(decoding: line, as: UTF8.self), tabSize: tabSize))
                line.removeAll(keepingCapacity: true)
            } else {
                line.append(byte)
            }
        }
        lines.append(expandTabs(String(decoding: line, as: UTF8.self), tabSize: tabSize))
        return lines
    }

    /// The text with "\n" at the end of every line, as CodeMirror keeps it.
    static func normalized(_ text: String) -> String {
        guard text.utf8.contains(carriageReturn) else {
            return text
        }
        var bytes: [UInt8] = []
        var afterReturn = false
        for byte in text.utf8 {
            if byte != newline || !afterReturn {
                bytes.append(byte == carriageReturn ? newline : byte)
            }
            afterReturn = byte == carriageReturn
        }
        return String(decoding: bytes, as: UTF8.self)
    }

    /// Each tab as the spaces up to the next multiple of `tabSize`, which is where CSS's `tab-size` puts it in a
    /// font whose characters are all as wide.
    static func expandTabs(_ line: String, tabSize: Int) -> String {
        guard tabSize > 0, line.contains("\t") else {
            return line
        }
        var shown = ""
        var column = 0
        for character in line {
            if character == "\t" {
                let count = tabSize - column % tabSize
                shown += String(repeating: " ", count: count)
                column += count
            } else {
                shown.append(character)
                column += 1
            }
        }
        return shown
    }
}
