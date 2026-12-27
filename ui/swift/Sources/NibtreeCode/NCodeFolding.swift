/// What can be folded in a text (`foldable` of `@codemirror/language`), and the blocks around a line for sticky
/// scroll. What is open is kept every so many lines, so that nothing above the screen is read again.
package struct NCodeFolding: Sendable {
    package static let step = 64
    /// At the start of line 0, `step`, two steps and so on, as far as anybody asked.
    private var known = [NCodeBlocks()]

    package init() {}

    /// For the tests: how many are known.
    package var count: Int { known.count }

    /// The text or its inks changed from this line on.
    package mutating func forget(from line: Int) {
        let kept = max(0, line) / Self.step + 1
        if kept < known.count {
            known.removeLast(known.count - kept)
        }
    }

    /// What is open at the start of a line.
    mutating func blocks(before line: Int, of source: NCodeSource, _ language: NCodeLanguage) -> NCodeBlocks {
        guard language.hasBlocks || language == .md else {
            return NCodeBlocks()
        }
        while known.count <= line / Self.step {
            let first = (known.count - 1) * Self.step
            var blocks = known[known.count - 1]
            blocks.walk(first..<first + Self.step, of: source, language)
            known.append(blocks)
        }
        let block = line / Self.step
        var blocks = known[block]
        blocks.walk(block * Self.step..<line, of: source, language)
        return blocks
    }

    // MARK: Folds

    /// Those of some lines that begin something which can be folded. Where it ends is not looked for.
    package mutating func foldable(
        in lines: Range<Int>, of source: NCodeSource, _ language: NCodeLanguage, tabSize: Int
    ) -> [Int] {
        let lines = lines.clamped(to: 0..<source.starts.count)
        guard language.canFold, !lines.isEmpty else {
            return []
        }
        var reader = NCodeFoldReader(
            source: source, language: language, tabSize: tabSize,
            blocks: blocks(before: lines.lowerBound, of: source, language), line: lines.lowerBound)
        return lines.filter { _ in reader.next() != nil }
    }

    /// What the arrow of a line hides; nil when nothing begins there.
    package mutating func fold(
        ofLine line: Int, of source: NCodeSource, _ language: NCodeLanguage, tabSize: Int
    ) -> Range<Int>? {
        guard language.canFold, source.starts.indices.contains(line) else {
            return nil
        }
        var reader = NCodeFoldReader(
            source: source, language: language, tabSize: tabSize,
            blocks: blocks(before: line, of: source, language), line: line)
        return reader.next().flatMap { reader.fold($0) }
    }

    /// The outermost of all of them, from the first line on (`foldAll`): after one it goes on behind the line where
    /// that ends. Reads the whole text once.
    package static func all(in source: NCodeSource, _ language: NCodeLanguage, tabSize: Int) -> [Range<Int>] {
        guard language.canFold else {
            return []
        }
        var reader = NCodeFoldReader(
            source: source, language: language, tabSize: tabSize, blocks: NCodeBlocks(), line: 0)
        var folds: [Range<Int>] = []
        while reader.line < source.starts.count {
            if let start = reader.next(), let fold = reader.fold(start) {
                folds.append(fold)
            }
        }
        return folds
    }
}

extension NCodeBlocks {
    mutating func walk(
        _ lines: Range<Int>, of source: NCodeSource, _ language: NCodeLanguage,
        onend: (NCodeBlock, Int) -> Void = { _, _ in }
    ) {
        let lines = lines.clamped(to: 0..<source.starts.count)
        guard !lines.isEmpty else {
            return
        }
        let end = lines.upperBound < source.starts.count ? source.starts[lines.upperBound] : source.length
        let range = source.starts[lines.lowerBound]..<end
        walk(
            source.slice(range), tones: source.tones(in: range), from: range.lowerBound, in: language, onend: onend)
    }
}

/// Goes through the lines of a text and finds what each begins.
struct NCodeFoldReader {
    let source: NCodeSource
    let language: NCodeLanguage
    let tabSize: Int
    /// What is open at the start of `line`.
    private(set) var blocks: NCodeBlocks
    /// The line that is read next.
    private(set) var line: Int

    /// What a line begins.
    enum Start {
        case block(NCodeBlock)
        /// What is indented below it, or belongs to it in Markdown: from here to the end of a later line.
        case lines(from: Int)
    }

    init(source: NCodeSource, language: NCodeLanguage, tabSize: Int, blocks: NCodeBlocks, line: Int) {
        self.source = source
        self.language = language
        self.tabSize = tabSize
        self.blocks = blocks
        self.line = line
    }

    /// Reads a line. The outermost of what it begins and does not end is what its arrow folds.
    mutating func next() -> Start? {
        let own = line
        let range = source.range(ofLine: own)
        if language == .md {
            let start = startOfMarkdown(own)
            step()
            return start.map { .lines(from: $0) }
        }
        step()
        guard own + 1 < source.starts.count else {
            return nil
        }
        if language == .yaml {
            return endOfYAML(own, isFirstOnly: true).map { _ in .lines(from: range.upperBound) }
        }
        if let block = blocks.open.first(where: { $0.folds && $0.from >= range.lowerBound }) {
            return .block(block)
        }
        return language == .python ? startOfBody(own).map { .lines(from: $0) } : nil
    }

    /// Reads on to where it ends.
    mutating func fold(_ start: Start) -> Range<Int>? {
        switch start {
        case .block(let block):
            var stop: Int?
            while stop == nil, line < source.starts.count {
                step { ended, place in
                    if ended.start == block.start, ended.kind == block.kind {
                        stop = place
                    }
                }
            }
            // The web leaves room for the end of a comment, also when there is none.
            let last = stop ?? source.length - (block.kind == .comment ? 2 : 0)
            // In its own line there is nothing to hide.
            let end = source.range(ofLine: source.line(at: block.from)).upperBound
            return end < last ? block.from..<last : nil
        case .lines(let from):
            let last: Int?
            switch language {
            case .md: last = endOfMarkdown(line - 1)
            case .yaml: last = endOfYAML(line - 1, isFirstOnly: false)
            default: last = endOfBody(line - 1)
            }
            guard let last else {
                return nil
            }
            while line <= last {
                step()
            }
            var end = source.range(ofLine: last).upperBound
            while end > from, source.unit(end - 1)?.isSpace == true, source.unit(end - 1) != .newline {
                end -= 1
            }
            return from < end ? from..<end : nil
        }
    }

    private mutating func step(_ onend: (NCodeBlock, Int) -> Void = { _, _ in }) {
        blocks.walk(line..<line + 1, of: source, language, onend: onend)
        line += 1
    }
}
