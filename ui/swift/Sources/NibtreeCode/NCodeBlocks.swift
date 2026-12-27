/// A piece of code that began and has not ended yet at some place: a bracket, a comment, a tag.
struct NCodeBlock: Equatable, Sendable {
    enum Kind: Equatable, Sendable {
        case brace, square, round, comment
        /// A text over more than one line, up to this quote.
        case string(quote: UInt16)
        /// A statement of SQL.
        case statement
        /// `<a href=...` before its `>`, and then all up to `</a>`.
        case tag, element
    }

    let kind: Kind
    /// Where it begins.
    let start: Int
    /// Behind what stays of it when it is folded.
    let from: Int
    /// The web folds it. The others are only counted.
    let folds: Bool
    /// Of a tag.
    var name: [UInt16] = []
}

/// What is open at a place of a text, and the way on from there. The inks tell strings and comments from code. The web
/// asks its syntax tree instead (`foldNodeProp` of each grammar).
struct NCodeBlocks: Equatable, Sendable {
    /// From the outside in.
    private(set) var open: [NCodeBlock] = []
    /// The signs of a Markdown fence that is open, and how many.
    var fence: (unit: UInt16, count: Int)?
    /// How far the lines under way are read; some signs take more than one unit.
    private var spot = 0

    static func == (one: NCodeBlocks, other: NCodeBlocks) -> Bool {
        one.open == other.open && one.fence?.unit == other.fence?.unit && one.fence?.count == other.fence?.count
    }

    /// Goes over whole lines that begin at `start`. `onend` hears of each block that ends, and where its fold does.
    mutating func walk(
        _ units: [UInt16], tones: [NCodeInk.Tone?], from start: Int, in language: NCodeLanguage,
        onend: (NCodeBlock, Int) -> Void = { _, _ in }
    ) {
        if language == .md {
            NCodeFences.walk(units, &fence)
            return
        }
        guard language.hasBlocks else {
            return
        }
        spot = 0
        let line = NCodeBlockLine(units: units, tones: tones, start: start, language: language)
        for index in units.indices where index >= spot {
            let (unit, tone) = (units[index], tones[index])
            // Most units say nothing.
            if unit.isLetter || unit == 32, language != .sql {
                continue
            }
            switch open.last?.kind {
            case .comment:
                let isLater = start + index - 1 > open[open.count - 1].start + 1
                if unit == .slash, index > 0, units[index - 1] == .star, isLater {
                    end(at: open.count - 1, start + index - 1, onend)
                } else if language == .rust, unit == .star, index > 0, units[index - 1] == .slash {
                    // They may be in others there.
                    spot = index + 1
                    begin(.comment, at: start + index - 1, from: start + index + 1)
                }
                continue
            case .string(let quote):
                if unit == .backslash, !language.isMarkup {
                    spot = index + 2
                } else if unit == quote, language != .python || line.isTriple(at: index) {
                    spot = index + (language == .python ? 3 : 1)
                    end(at: open.count - 1, start + spot, onend)
                }
                continue
            default: break
            }
            if tone == .comment {
                let isBlock = unit == .slash && line.unit(index + 1) == .star && language.hasBlockComments
                if isBlock, line.isFirstComment(index) {
                    spot = index + 2
                    begin(.comment, at: start + index, from: start + index + 2, folds: true)
                }
                continue
            }
            if language.isMarkup, open.last?.kind == .tag, unit == .quote || unit == .apostrophe {
                // The value may be code with other inks.
                begin(.string(quote: unit), at: start + index, from: start + index)
                continue
            }
            if tone == .string {
                if language == .python, line.isTriple(at: index) {
                    spot = index + 3
                    begin(.string(quote: unit), at: start + index, from: start + line.end(after: index), folds: true)
                } else if language == .sql {
                    beginStatement(at: index, line)
                }
                continue
            }
            read(unit, at: index, line, onend)
        }
    }

    private mutating func read(
        _ unit: UInt16, at index: Int, _ line: NCodeBlockLine, _ onend: (NCodeBlock, Int) -> Void
    ) {
        let place = line.start + index
        if line.language == .sql {
            if unit == .semicolon, open.last?.kind == .statement {
                end(at: open.count - 1, place + 1, onend)
            } else if !unit.isSpace {
                beginStatement(at: index, line)
            }
            return
        }
        if line.language.hasTags, readTag(unit, at: index, line, onend) {
            return
        }
        let top = open.last?.kind
        // Between tags and in them only braces hold code, and in HTML nothing does.
        let isInMarkup = line.language.isPage ? !isInScript : top == .tag || top == .element
        let isBrace = unit == .openBrace || unit == .closeBrace
        guard !isInMarkup || (isBrace && line.language.hasBraces) else {
            return
        }
        switch unit {
        case .openBrace, .openSquare, .openRound:
            let kind: NCodeBlock.Kind = isBrace ? .brace : unit == .openSquare ? .square : .round
            begin(kind, at: place, from: place + 1, folds: !isInMarkup && line.folds(at: index))
        case .closeBrace: close(.brace, at: place, onend)
        case .closeSquare: close(.square, at: place, onend)
        case .closeRound: close(.round, at: place, onend)
        default: break
        }
    }

    /// In a page only what is in `<script>` and `<style>` is code.
    private var isInScript: Bool {
        guard let page = open.last(where: { $0.kind == .element || $0.kind == .tag }) else {
            return false
        }
        return page.kind == .element && NCodeBlockLine.scripts.contains(page.name)
    }

    private mutating func beginStatement(at index: Int, _ line: NCodeBlockLine) {
        if open.isEmpty {
            // Of a long line the web keeps so many letters.
            let from = min(index + 100, line.end(after: index))
            begin(.statement, at: line.start + index, from: line.start + from, folds: true)
        }
    }

    // MARK: Beginning and ending

    private mutating func begin(
        _ kind: NCodeBlock.Kind, at start: Int, from: Int, folds: Bool = false, name: [UInt16] = []
    ) {
        open.append(NCodeBlock(kind: kind, start: start, from: from, folds: folds, name: name))
    }

    /// The block and all that is still open in it end here.
    private mutating func end(at index: Int, _ place: Int, _ onend: (NCodeBlock, Int) -> Void) {
        while open.count > index {
            onend(open.removeLast(), place)
        }
    }

    /// A closing bracket ends its own kind. One that nothing waits for ends nothing: `)` and `]` do not look further
    /// than the braces around them.
    private mutating func close(_ kind: NCodeBlock.Kind, at place: Int, _ onend: (NCodeBlock, Int) -> Void) {
        for index in open.indices.reversed() {
            let other = open[index].kind
            if other == kind {
                end(at: index, place, onend)
                return
            }
            if other == .element || other == .tag || (other == .brace && kind != .brace) {
                return
            }
        }
    }

    // MARK: Tags

    /// True when the sign belongs to a tag, or is none of code.
    private mutating func readTag(
        _ unit: UInt16, at index: Int, _ line: NCodeBlockLine, _ onend: (NCodeBlock, Int) -> Void
    ) -> Bool {
        let place = line.start + index
        if open.last?.kind == .tag {
            if unit == .greater {
                endTag(at: index, line, onend)
                return true
            }
        }
        guard unit == .less, line.language != .svelte || open.last?.kind != .brace || isInScript else {
            return false
        }
        if line.unit(index + 1) == .slash {
            let name = line.name(at: index + 2)
            guard line.isTag(at: index + 2), !line.language.isPage || !isInScript || endsScript(name) else {
                return false
            }
            spot = line.index(after: .greater, from: index)
            if let mate = open.lastIndex(where: { $0.kind == .element && $0.name == name }) {
                end(at: mate, place, onend)
            }
            return true
        }
        guard line.isTag(at: index + 1), !line.language.isPage || !isInScript else {
            return false
        }
        let name = line.name(at: index + 1)
        spot = index + 1 + name.count
        begin(.tag, at: place, from: line.start + spot, folds: !line.language.isMarkup, name: name)
        return true
    }

    private func endsScript(_ name: [UInt16]) -> Bool {
        open.last(where: { $0.kind == .element })?.name == name
    }

    /// Its `>`: all behind it is in the element, unless it ends there.
    private mutating func endTag(at index: Int, _ line: NCodeBlockLine, _ onend: (NCodeBlock, Int) -> Void) {
        let tag = open[open.count - 1]
        let isClosed = line.unit(index - 1) == .slash && line.language != .html
        end(at: open.count - 1, line.start + index - (isClosed ? 1 : 0), onend)
        if !isClosed, !line.language.isPage || !NCodeBlockLine.empty.contains(tag.name) {
            begin(.element, at: tag.start, from: line.start + index + 1, folds: true, name: tag.name)
        }
    }
}
