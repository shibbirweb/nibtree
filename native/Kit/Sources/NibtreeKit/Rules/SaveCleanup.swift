/// What a save tidies up (Settings, Editor, Saving; `src/lib/editor/saveCleanup.ts`).
public struct SaveCleanup: Sendable {
    public var trimsTrailingWhitespace = false
    public var insertsFinalNewline = false
    public var trimsFinalNewlines = false
    /// Two spaces or more at the end of a Markdown line are a line break, which stays.
    public var isMarkdown = false
    /// Lines with a caret, counted from 1. An auto save leaves them, so that the space someone just typed before the
    /// next word stays.
    public var keptLines: Set<Int> = []

    public init() {}

    var isOff: Bool { !trimsTrailingWhitespace && !insertsFinalNewline && !trimsFinalNewlines }

    /// The changes in the order of the text; none when it is tidy already.
    public func changes(in text: String) -> [TextChange] {
        let units = isOff ? [] : Array(text.utf16)
        guard !units.isEmpty else {
            return []
        }
        let lines = Self.lines(of: units)
        let cut = trimsFinalNewlines ? finalCut(lines, units) : nil
        var changes: [TextChange] = []
        if trimsTrailingWhitespace {
            for (index, line) in lines.prefix(cut?.lines ?? lines.count).enumerated()
            where !keptLines.contains(index + 1) {
                let count = trailing(of: units[line])
                if count > 0 {
                    changes.append(TextChange(from: line.upperBound - count, to: line.upperBound, insert: ""))
                }
            }
        }
        if let cut {
            // What is left ends with a newline, or is empty.
            changes.append(TextChange(from: cut.from, to: units.count, insert: ""))
        } else if insertsFinalNewline {
            endWithNewline(&changes, lines, end: units.count)
        }
        return changes
    }

    /// Where each line is, without its newline.
    private static func lines(of units: [UInt16]) -> [Range<Int>] {
        var (lines, start) = ([Range<Int>](), 0)
        for (index, unit) in units.enumerated() where unit == UInt16(ascii: "\n") {
            lines.append(start..<index)
            start = index + 1
        }
        lines.append(start..<units.count)
        return lines
    }

    /// The empty lines at the end: how many lines stay, and where the rest begins. Nil when nothing goes.
    private func finalCut(_ lines: [Range<Int>], _ units: [UInt16]) -> (lines: Int, from: Int)? {
        let written = (lines.lastIndex { !units[$0].allSatisfy(Self.isBlank) } ?? -1) + 1
        let caret = keptLines.filter { $0 <= lines.count }.max() ?? 0
        let last = max(written, caret)
        guard last < lines.count, lines[last].lowerBound < units.count else {
            return nil
        }
        return (last, lines[last].lowerBound)
    }

    private func endWithNewline(_ changes: inout [TextChange], _ lines: [Range<Int>], end: Int) {
        let last = lines[lines.count - 1]
        let isTrimmed = changes.last?.to == end && !changes.isEmpty
        let rest = (isTrimmed ? changes[changes.count - 1].from : last.upperBound) - last.lowerBound
        // An empty last line is the newline before it, and an empty text stays empty.
        guard rest > 0 else {
            return
        }
        if isTrimmed {
            changes[changes.count - 1].insert = "\n"
        } else {
            changes.append(TextChange(from: end, to: end, insert: "\n"))
        }
    }

    /// How many spaces and tabs at the end of a line go.
    private func trailing(of line: ArraySlice<UInt16>) -> Int {
        let run = line.reversed().prefix { $0 == UInt16(ascii: " ") || $0 == UInt16(ascii: "\t") }
        let isBreak = isMarkdown && run.count >= 2 && run.count < line.count && !run.contains(UInt16(ascii: "\t"))
        return isBreak ? 0 : run.count
    }

    /// What JavaScript's `trim` takes away.
    private static func isBlank(_ unit: UInt16) -> Bool {
        switch unit {
        case 9...13, 32, 0xA0, 0x1680, 0x2000...0x200A, 0x2028, 0x2029, 0x202F, 0x205F, 0x3000, 0xFEFF: true
        default: false
        }
    }
}
