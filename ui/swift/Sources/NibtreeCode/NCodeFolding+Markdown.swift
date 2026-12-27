/// The fences around code in Markdown.
enum NCodeFences {
    /// Goes over whole lines, with the fence that is open before them.
    static func walk(_ units: [UInt16], _ fence: inout (unit: UInt16, count: Int)?) {
        for line in units.split(separator: .newline) {
            guard let mark = mark(line) else {
                continue
            }
            if let open = fence {
                if mark.unit == open.unit, mark.count >= open.count, mark.isPlain {
                    fence = nil
                }
            } else {
                fence = (mark.unit, mark.count)
            }
        }
    }

    /// Three or more backquotes or tildes at the start of a line.
    static func mark(_ line: ArraySlice<UInt16>) -> (unit: UInt16, count: Int, isPlain: Bool)? {
        // In a list they stand further in.
        let words = line.drop { $0.isSpace }
        guard let unit = words.first, unit == 96 || unit == 126 else {
            return nil
        }
        let count = words.prefix { $0 == unit }.count
        let rest = words.dropFirst(count)
        guard count >= 3, unit == 126 || !rest.contains(96) else {
            return nil
        }
        return (unit, count, rest.allSatisfy(\.isSpace))
    }
}

/// What folds in Markdown: a heading with all up to the next one of its level, and each piece of more than one line.
extension NCodeFoldReader {
    fileprivate enum Piece: Equatable {
        case blank, fence, words, quote
        case heading(level: Int)
        case item(indent: Int)
        /// A line across the page.
        case rule
    }

    private func units(_ line: Int) -> [UInt16] {
        line < source.starts.count ? source.slice(source.range(ofLine: line)) : []
    }

    private func piece(_ line: Int) -> Piece {
        let units = units(line)
        let lead = units.prefix { $0.isSpace }.count
        let words = units[lead...]
        guard let first = words.first else {
            return .blank
        }
        if NCodeFences.mark(units[...]) != nil {
            return .fence
        }
        let signs = words.prefix { $0 == 35 }.count
        if (1...6).contains(signs), lead < 4, words.dropFirst(signs).first?.isSpace ?? true {
            return .heading(level: signs)
        }
        if first == 62 {
            return .quote
        }
        if first == 42 || first == 45 || first == 95, words.allSatisfy({ $0 == first || $0.isSpace }),
            words.count(where: { $0 == first }) >= 3
        {
            return .rule
        }
        let isBullet = first == 42 || first == 45 || first == 43
        let digits = isBullet ? 1 : words.prefix { $0.isDigit }.count
        let sign = isBullet ? 1 : digits + 1
        if digits > 0, isBullet || [46, 41].contains(words.dropFirst(digits).first ?? 0),
            words.dropFirst(sign).first?.isSpace ?? false
        {
            return .item(indent: lead + sign + 1)
        }
        return .words
    }

    /// `===` or `---` under a line makes it a heading.
    private func underline(_ line: Int) -> Int? {
        let words = units(line).drop { $0.isSpace }
        guard let first = words.first, first == 61 || first == 45, words.allSatisfy({ $0 == first || $0.isSpace })
        else {
            return nil
        }
        return first == 61 ? 1 : 2
    }

    private func level(_ line: Int) -> Int? {
        switch piece(line) {
        case .heading(let level): level
        case .words: underline(line + 1)
        default: nil
        }
    }

    /// Where the fold of a line begins, which is its end; nil when it has none. The fence is that before the line.
    func startOfMarkdown(_ line: Int) -> Int? {
        guard blocks.fence == nil, line + 1 < source.starts.count, endOfMarkdown(line, isFirstOnly: true) != nil else {
            return nil
        }
        return source.range(ofLine: line).upperBound
    }

    /// The last line that belongs to a line, or with `isFirstOnly` any after it.
    func endOfMarkdown(_ line: Int, isFirstOnly: Bool = false) -> Int? {
        let count = source.starts.count
        if let level = level(line) {
            return endOfSection(line, level, isFirstOnly: isFirstOnly)
        }
        let own = piece(line)
        var last: Int?
        switch own {
        case .blank, .rule, .heading: return nil
        case .fence:
            let open = NCodeFences.mark(units(line)[...])
            for next in line + 1..<max(line + 1, count) {
                last = next
                if isFirstOnly {
                    break
                }
                if let open, let mark = NCodeFences.mark(units(next)[...]), mark.unit == open.unit,
                    mark.count >= open.count, mark.isPlain
                {
                    break
                }
            }
        case .quote, .words:
            // Only the first line of it has an arrow.
            let above = line > 0 ? piece(line - 1) : .blank
            let isFirst = own == .quote ? above != .quote : above != .words && above != .quote && !above.isItem
            guard isFirst else {
                return nil
            }
            for next in line + 1..<max(line + 1, count) {
                guard piece(next) == own || (own == .quote && piece(next) == .words) else {
                    break
                }
                last = next
                if isFirstOnly {
                    break
                }
            }
        case .item(let indent):
            for next in line + 1..<max(line + 1, count) {
                let piece = piece(next)
                if piece == .blank {
                    continue
                }
                let columns = source.leadColumns(ofLine: next, tabSize: tabSize) ?? 0
                // Words right below go on with it wherever they stand.
                guard columns >= indent || (piece == .words && self.piece(next - 1) != .blank) else {
                    break
                }
                last = next
                if isFirstOnly {
                    break
                }
            }
        }
        return last
    }

    private func endOfSection(_ line: Int, _ level: Int, isFirstOnly: Bool) -> Int? {
        var (last, fence): (Int?, (unit: UInt16, count: Int)?) = (nil, nil)
        let isUnderlined = piece(line) == .words
        for next in line + 1..<max(line + 1, source.starts.count) {
            let isInside = fence != nil
            NCodeFences.walk(units(next), &fence)
            if isInside || fence != nil {
                last = next
            } else if next == line + 1, isUnderlined {
                last = next
            } else if let other = self.level(next), other <= level {
                break
            } else if piece(next) != .blank {
                last = next
            }
            if isFirstOnly, last != nil {
                break
            }
        }
        return last
    }
}

extension NCodeFoldReader.Piece {
    fileprivate var isItem: Bool {
        if case .item = self {
            return true
        }
        return false
    }
}
