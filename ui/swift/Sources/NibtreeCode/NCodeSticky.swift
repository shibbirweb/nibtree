/// Sticky scroll: which lines stay above the editor's text for the line at its top (`src/lib/editor/stickyScope.ts`).
/// Lines count from 0.
package enum NCodeSticky {
    /// So many at most.
    package static let mostLines = 5
    /// How many lines the rules for indentation and headings look back.
    static let mostRead = 2000

    /// Lines that belong together and hold the one at the top.
    package struct Scope: Equatable, Sendable {
        package let start: Int
        package let end: Int

        package init(start: Int, end: Int) {
            self.start = start
            self.end = end
        }
    }

    /// A line with nothing but opening brackets says nothing about its block.
    package static func onlyOpens(_ line: [UInt16]) -> Bool {
        let words = line.filter { !$0.isSpace }
        let isPlain = words.allSatisfy { $0 == .openBrace || $0 == .openSquare || $0 == .openRound }
        return isPlain && !words.isEmpty && line.drop { $0.isSpace }.prefix(words.count).elementsEqual(words)
    }

    /// The first line of each scope that began above `top` and still goes on there, from the outside in. A lone opening
    /// bracket gives way to the line before it, which names the block.
    package static func headers(_ scopes: [Scope], top: Int, text: (Int) -> [UInt16]) -> [Int] {
        var headers: [Int] = []
        for start in scopes.filter({ $0.start < top && $0.end >= top }).map(\.start).sorted() {
            var line = start
            let last = headers.last ?? -1
            if onlyOpens(text(line)) {
                var above = line - 1
                while above > last, text(above).allSatisfy(\.isSpace) {
                    above -= 1
                }
                if above > last {
                    line = above
                }
            }
            if line > last {
                headers.append(line)
            }
            if headers.count == mostLines {
                break
            }
        }
        return headers
    }

    /// The pinned lines cover the first ones of the view, so the line below them decides: `below` gives the one under
    /// so many. Two rounds settle it, without a loop that could flicker.
    package static func lines(
        top: Int, scopes: (Int) -> [Scope], below: (Int) -> Int, text: (Int) -> [UInt16]
    ) -> [Int] {
        let first = headers(scopes(top), top: top, text: text)
        guard !first.isEmpty else {
            return first
        }
        let next = below(first.count)
        return headers(scopes(next), top: next, text: text)
    }

    // MARK: Without brackets

    /// Each line above with less indentation than the one before opens a scope. A blank line at the top counts as the
    /// next one with code.
    package static func byIndent(_ line: Int, lineCount: Int, columns: (Int) -> Int?) -> [Scope] {
        let next = (line..<max(line, min(lineCount, line + mostRead))).lazy.compactMap(columns).first
        guard var indent = next, indent > 0 else {
            return []
        }
        var scopes: [Scope] = []
        for above in stride(from: line - 1, through: max(0, line - mostRead), by: -1) where indent > 0 {
            if let own = columns(above), own < indent {
                scopes.append(Scope(start: above, end: line))
                indent = own
            }
        }
        return scopes.reversed()
    }

    /// The level of a Markdown heading with `#`, or 0.
    package static func headingLevel(_ line: [UInt16]) -> Int {
        let lead = line.prefix { $0 == 32 }.count
        let level = line.dropFirst(lead).prefix { $0 == 35 }.count
        let isHeading = lead <= 3 && (1...6).contains(level) && line.dropFirst(lead + level).first?.isSpace ?? true
        return isHeading ? level : 0
    }

    /// The headings above, each of a smaller level than the one after it. One at the top closes those of its level.
    package static func byHeading(_ line: Int, text: (Int) -> [UInt16]) -> [Scope] {
        var scopes: [Scope] = []
        let own = headingLevel(text(line))
        var below = own == 0 ? 7 : own
        for above in stride(from: line - 1, through: max(0, line - mostRead), by: -1) where below > 1 {
            let level = headingLevel(text(above))
            if level > 0, level < below {
                scopes.append(Scope(start: above, end: line))
                below = level
            }
        }
        return scopes.reversed()
    }
}

extension NCodeFolding {
    /// The first units of a line, more than any rule here asks for.
    private static func start(ofLine line: Int, of source: NCodeSource) -> [UInt16] {
        let range = source.range(ofLine: line)
        return source.slice(range.lowerBound..<min(range.upperBound, range.lowerBound + 400))
    }

    /// The lines to pin when `top` is the first one in view (`scopeSource`): by headings in Markdown, by the blocks
    /// that fold where the web has a grammar, and by indentation in all others.
    package mutating func sticky(
        top: Int, below: (Int) -> Int, of source: NCodeSource, _ language: NCodeLanguage, tabSize: Int
    ) -> [Int] {
        let text = { Self.start(ofLine: $0, of: source) }
        let columns = { source.leadColumns(ofLine: $0, tabSize: tabSize) }
        return NCodeSticky.lines(
            top: top,
            scopes: { line in
                if language == .md {
                    return NCodeSticky.byHeading(line, text: text)
                }
                guard language.hasBlocks, language != .python else {
                    let scopes = NCodeSticky.byIndent(line, lineCount: source.starts.count, columns: columns)
                    return language == .python ? scopes.map { Self.named($0, of: source) } : scopes
                }
                return blocks(before: line, of: source, language).open.filter(\.folds).map { block in
                    let start = Self.firstLine(source.line(at: block.start), at: block.start, of: source)
                    return NCodeSticky.Scope(start: start, end: line)
                }
            },
            below: below, text: text)
    }

    /// A block after a long signature begins on its `) {` line; the signature names it.
    private static func firstLine(_ line: Int, at place: Int, of source: NCodeSource) -> Int {
        let lead = source.lead(ofLine: line).count
        let first = source.unit(source.starts[line] + lead)
        guard first == .closeRound || first == .closeSquare else {
            return line
        }
        return source.firstLine(of: place)
    }

    private static func named(_ scope: NCodeSticky.Scope, of source: NCodeSource) -> NCodeSticky.Scope {
        let end = source.range(ofLine: scope.start).upperBound
        return NCodeSticky.Scope(start: firstLine(scope.start, at: end, of: source), end: scope.end)
    }
}
