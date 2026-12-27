/// Which spaces and tabs a code editor draws, the setting "Render whitespace".
public enum NCodeWhitespace: String, CaseIterable, Sendable {
    case none, boundary, selection, trailing, all
}

/// A stretch of spaces, or one tab, in units of a line or of a text (`src/lib/editor/whitespace.ts`).
package struct NCodeSpaces: Hashable, Sendable {
    package let range: Range<Int>
    package let isTab: Bool

    package init(_ range: Range<Int>, isTab: Bool) {
        self.range = range
        self.isTab = isTab
    }

    /// The ones of a line that a mode draws; `selection` has the same as `all`, clipped later.
    package static func runs(in line: [UInt16], _ mode: NCodeWhitespace) -> [NCodeSpaces] {
        guard mode != .none else {
            return []
        }
        var index = 0
        if mode == .trailing {
            index = line.count
            while index > 0, isBlank(line[index - 1]) {
                index -= 1
            }
        }
        var runs: [NCodeSpaces] = []
        while index < line.count {
            guard isBlank(line[index]) else {
                index += 1
                continue
            }
            if line[index] == tab {
                runs.append(NCodeSpaces(index..<index + 1, isTab: true))
                index += 1
                continue
            }
            let start = index
            while index < line.count, line[index] == space {
                index += 1
            }
            let isBetweenWords =
                index - start == 1 && start > 0 && index < line.count && !isBlank(line[start - 1])
                && !isBlank(line[index])
            if mode != .boundary || !isBetweenWords {
                runs.append(NCodeSpaces(start..<index, isTab: false))
            }
        }
        return runs
    }

    private static let (space, tab) = (UInt16(ascii: " "), UInt16(ascii: "\t"))

    private static func isBlank(_ unit: UInt16) -> Bool { unit == space || unit == tab }

    /// The parts inside selections, which are places of the text; the line starts at `start`.
    package static func clipped(_ runs: [NCodeSpaces], from start: Int, to selections: [Range<Int>]) -> [NCodeSpaces] {
        runs.flatMap { run in
            selections.compactMap { selection in
                let part = (start + run.range.lowerBound..<start + run.range.upperBound).clamped(to: selection)
                return part.isEmpty ? nil : NCodeSpaces(part, isTab: run.isTab)
            }
        }
    }
}
