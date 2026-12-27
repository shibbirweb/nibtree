import Foundation

/// One search with a pattern. Line by line, as `RegExpCursor` goes, or over the whole text when the pattern can match
/// the end of a line.
final class NCodeFindRun {
    let text: NCodeFindText
    let limit: NCodeFindLimit
    /// Returns nil for a match that does not count, and false when it wants no more.
    let visit: (NCodeMatch) -> Bool?
    /// Where the last match ended. An empty one there is none.
    private var end = -1
    private var isDone = false
    private var problem: (any Error)?

    init(text: NCodeFindText, limit: NCodeFindLimit, visit: @escaping (NCodeMatch) -> Bool?) {
        self.text = text
        self.limit = limit
        self.visit = visit
    }

    func run(_ pattern: NCodeFindPattern, in range: Range<Int>) throws {
        if pattern.goesOverLines {
            let written = try pattern.written(longestLine: pattern.looksBehind ? text.units.count : 1)
            try search(written, in: 0..<text.units.count, from: range.lowerBound, to: range.upperBound)
            return
        }
        let lines = text.line(at: range.lowerBound)...text.line(at: range.upperBound)
        let longest = pattern.looksBehind ? lines.map { text.units(ofLine: $0).count }.max() ?? 1 : 1
        let written = try pattern.written(longestLine: longest)
        for line in lines where !isDone {
            if line % 200 == 199 {
                try limit.check()
            }
            let units = text.units(ofLine: line)
            try search(written, in: units, from: max(units.lowerBound, range.lowerBound), to: range.upperBound)
        }
    }

    /// Searches from a place in a part of the text and sees nothing outside of the part. A match begins before `last`
    /// or at it.
    private func search(
        _ written: NCodeFindPattern.Written, in part: Range<Int>, from start: Int, to last: Int
    ) throws {
        guard start <= part.upperBound else {
            return
        }
        problem = nil
        let string = String(decoding: text.units[part], as: UTF16.self)
        written.expression.enumerateMatches(
            in: string,
            options: [.reportProgress, .reportCompletion, .withTransparentBounds, .withoutAnchoringBounds],
            range: NSRange(location: start - part.lowerBound, length: part.upperBound - start)
        ) { result, flags, stop in
            let goesOn = result.map { self.take($0, written, part.lowerBound, last) } ?? self.isInTime(flags)
            if !goesOn {
                stop.pointee = true
            }
        }
        if let problem {
            throw problem
        }
    }

    /// macOS asks this now and then, and when it gave up.
    private func isInTime(_ flags: NSRegularExpression.MatchingFlags) -> Bool {
        do {
            if flags.contains(.internalError) {
                throw NCodeFindLimit.Passed()
            }
            try limit.check()
        } catch {
            problem = error
        }
        return problem == nil
    }

    private func take(
        _ result: NSTextCheckingResult, _ written: NCodeFindPattern.Written, _ offset: Int, _ last: Int
    ) -> Bool {
        let place = { (index: Int) -> Range<Int>? in
            let range = result.range(at: index)
            return range.location == NSNotFound ? nil : range.location + offset..<NSMaxRange(range) + offset
        }
        guard let range = place(0) else {
            return true
        }
        guard range.lowerBound <= last else {
            isDone = true
            return false
        }
        if range.isEmpty, range.lowerBound <= end {
            return true
        }
        let groups = written.groups.map { group -> Range<Int>? in
            guard let own = place(group.number) else {
                return nil
            }
            let isOld = group.starts.contains { (place($0)?.lowerBound ?? 0) > own.lowerBound }
            return isOld ? nil : own
        }
        guard let goesOn = visit(NCodeMatch(range, groups: groups)) else {
            return true
        }
        end = range.upperBound
        isDone = !goesOn
        return goesOn
    }
}
