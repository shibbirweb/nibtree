import AppKit
import NibtreeCode

/// Which rows and lines are in a part of the view. A fold joins several lines in one row.
extension NCodeEditorText {
    /// Units that stand together in a row: a line, a part of a wrapped one, or what a fold leaves of one.
    struct Row {
        let line: Int
        /// Without the end of the line.
        let units: Range<Int>
        let box: CGRect
        /// No fold is before it in its row.
        let isAtStart: Bool
    }

    /// The rows without those that wrapping adds.
    func seenRows(in rect: CGRect) -> Range<Int> {
        guard wraps else {
            let row = { (y: CGFloat) -> Int in
                let above = (y - self.textContainerOrigin.y) / self.rowLine.height
                return Int(min(CGFloat(self.codeRows.count - 1), max(0, above)))
            }
            return row(rect.minY)..<row(rect.maxY) + 1
        }
        let seen = lines(from: rect.minY, to: rect.maxY)
        guard let first = seen.first, let last = seen.last else {
            return 0..<1
        }
        return codeRows.row(ofLine: first.number - 1)..<codeRows.row(ofLine: last.number - 1) + 1
    }

    /// The lines that begin the rows in view, as ranges: a fold ends one.
    func firstLines(in rect: CGRect) -> [Range<Int>] {
        runs(seenRows(in: rect).map { codeRows.lines(ofRow: $0).lowerBound })
    }

    /// The lines with something to see, also those behind a fold.
    func shownLines(in rect: CGRect) -> [Range<Int>] {
        guard !folds.isEmpty else {
            return firstLines(in: rect)
        }
        return runs(
            seenRows(in: rect).flatMap { row in
                parts(ofRow: row).map { line(at: $0.lowerBound) }
            })
    }

    private func runs(_ lines: [Int]) -> [Range<Int>] {
        var runs: [Range<Int>] = []
        for line in lines {
            if let last = runs.last, line <= last.upperBound {
                runs[runs.count - 1] = last.lowerBound..<max(last.upperBound, line + 1)
            } else {
                runs.append(line..<line + 1)
            }
        }
        return runs
    }

    func units(ofLine line: Int) -> Range<Int> {
        starts[line]..<(line + 1 < starts.count ? starts[line + 1] - 1 : storage.length)
    }

    /// All units of a row, with what its folds hide.
    func units(ofRow row: Int) -> Range<Int> {
        let lines = codeRows.lines(ofRow: row)
        return starts[lines.lowerBound]..<units(ofLine: lines.upperBound).upperBound
    }

    /// What shows of them.
    private func parts(ofRow row: Int) -> [Range<Int>] {
        folds.isEmpty ? [units(ofRow: row)] : folds.shown(in: units(ofRow: row))
    }

    func rows(in rect: CGRect) -> [Row] {
        guard wraps, let layoutManager, let textContainer else {
            return seenRows(in: rect).flatMap { row in
                let box = lineBox(codeRows.lines(ofRow: row).lowerBound)
                return parts(ofRow: row).enumerated().map { index, units in
                    Row(line: line(at: units.lowerBound), units: units, box: box, isAtStart: index == 0)
                }
            }
        }
        let room = CGRect(
            x: 0, y: rect.minY - textContainerOrigin.y, width: Self.endless.width, height: max(1, rect.height))
        var rows: [Row] = []
        layoutManager.enumerateLineFragments(
            forGlyphRange: layoutManager.glyphRange(forBoundingRect: room, in: textContainer)
        ) { box, _, _, glyphs, _ in
            let range = layoutManager.characterRange(forGlyphRange: glyphs, actualGlyphRange: nil)
            let own = range.location..<NSMaxRange(range)
            let box = box.offsetBy(dx: self.textContainerOrigin.x, dy: self.textContainerOrigin.y)
            for part in self.folds.isEmpty ? [own] : self.folds.shown(in: own) {
                let line = self.line(at: part.lowerBound)
                rows.append(
                    Row(
                        line: line, units: part.clamped(to: self.units(ofLine: line)), box: box,
                        isAtStart: part.lowerBound == own.lowerBound))
            }
        }
        return rows
    }

    /// The units of rows, those of neighbors as one range.
    func seenUnits(of rows: [Row]) -> [Range<Int>] {
        var ranges: [Range<Int>] = []
        for row in rows {
            if let last = ranges.last, row.units.lowerBound <= last.upperBound + 1 {
                ranges[ranges.count - 1] = last.lowerBound..<max(last.upperBound, row.units.upperBound)
            } else {
                ranges.append(row.units)
            }
        }
        return ranges
    }
}
