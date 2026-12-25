/// How words of a rich document are marked. `raw` is a piece of HTML, shown and kept as it is written.
struct NRichMarks: OptionSet, Hashable, Sendable {
    let rawValue: Int

    static let bold = NRichMarks(rawValue: 1)
    static let italic = NRichMarks(rawValue: 2)
    static let strike = NRichMarks(rawValue: 4)
    static let code = NRichMarks(rawValue: 8)
    static let raw = NRichMarks(rawValue: 16)
}

struct NRichLink: Hashable, Sendable {
    var address: String
    var title = ""
}

struct NRichStyle: Hashable, Sendable {
    var marks: NRichMarks = []
    var link: NRichLink?
}

/// Something in the text that is one character long.
enum NRichAtom: Hashable, Sendable {
    case image(address: String, alt: String, title: String)
    case lineBreak
}

/// Words of one style, or one atom.
struct NRichRun: Hashable, Sendable {
    var text: [UInt16]
    var style = NRichStyle()
    var atom: NRichAtom?
}

/// The words of one block, in UTF-16 units. A newline in it is the source's own line break in a paragraph.
struct NRichText: Hashable, Sendable {
    /// Neighbors differ, and none is empty.
    private(set) var runs: [NRichRun] = []

    init() {}

    init(_ text: String, style: NRichStyle = NRichStyle()) {
        append(NRichRun(text: Array(text.utf16), style: style))
    }

    init(_ units: some Collection<UInt16>, style: NRichStyle = NRichStyle()) {
        append(NRichRun(text: Array(units), style: style))
    }

    init(_ atom: NRichAtom, style: NRichStyle = NRichStyle()) {
        append(NRichRun(text: [0xFFFC], style: style, atom: atom))
    }

    var length: Int { runs.reduce(0) { $0 + $1.text.count } }
    var isEmpty: Bool { runs.isEmpty }
    var units: [UInt16] { runs.flatMap(\.text) }

    /// The words as plain text: an image is its `alt`.
    var plain: String {
        runs.map { run in
            switch run.atom {
            case .image(_, let alt, _): alt
            case .lineBreak: "\n"
            case nil: String(decoding: run.text, as: UTF16.self)
            }
        }.joined()
    }

    // MARK: Changing

    mutating func append(_ run: NRichRun) {
        if run.text.isEmpty {
            return
        }
        if run.atom == nil, let last = runs.last, last.atom == nil, last.style == run.style {
            runs[runs.count - 1].text += run.text
        } else {
            runs.append(run)
        }
    }

    mutating func append(_ text: NRichText) {
        text.runs.forEach { append($0) }
    }

    func slice(_ range: Range<Int>) -> NRichText {
        var out = NRichText()
        var start = 0
        for run in runs {
            let own = start..<(start + run.text.count)
            start = own.upperBound
            guard own.overlaps(range) else {
                continue
            }
            let part = own.clamped(to: range)
            var piece = run
            piece.text = Array(run.text[(part.lowerBound - own.lowerBound)..<(part.upperBound - own.lowerBound)])
            out.append(piece)
        }
        return out
    }

    mutating func replace(_ range: Range<Int>, with text: NRichText) {
        var out = slice(0..<range.lowerBound)
        out.append(text)
        out.append(slice(range.upperBound..<max(range.upperBound, length)))
        self = out
    }

    mutating func restyle(_ range: Range<Int>, _ change: (inout NRichStyle) -> Void) {
        var part = NRichText()
        for var run in slice(range).runs {
            change(&run.style)
            part.append(run)
        }
        replace(range, with: part)
    }

    // MARK: Reading

    /// The run with the character at `offset`, and where it is.
    func run(at offset: Int) -> (run: NRichRun, range: Range<Int>)? {
        var start = 0
        for run in runs {
            let end = start + run.text.count
            if offset < end {
                return offset >= start ? (run, start..<end) : nil
            }
            start = end
        }
        return nil
    }

    /// What typed words at `offset` look like: the ones before them, or at the start the ones after. Only the inside of
    /// a link goes on with it.
    func typingStyle(at offset: Int) -> NRichStyle {
        let (before, after) = (run(at: offset - 1)?.run.style, run(at: offset)?.run.style)
        guard var style = before ?? after else {
            return NRichStyle()
        }
        if before == nil || after == nil || before?.link != after?.link {
            style.link = nil
        }
        style.marks.remove(.raw)
        return style
    }

    /// The piece of HTML `offset` is inside of: a caret goes around it.
    func rawRange(around offset: Int) -> Range<Int>? {
        guard let found = run(at: offset), found.run.style.marks.contains(.raw), found.range.lowerBound < offset else {
            return nil
        }
        return found.range
    }

    /// All of the link at `offset`, or the one that ends there.
    func linkRange(at offset: Int) -> Range<Int>? {
        guard let spot = [offset, offset - 1].first(where: { run(at: $0)?.run.style.link != nil }),
            let link = run(at: spot)?.run.style.link
        else {
            return nil
        }
        var (low, high) = (spot, spot + 1)
        while let before = run(at: low - 1), before.run.style.link == link {
            low = before.range.lowerBound
        }
        while let after = run(at: high), after.run.style.link == link {
            high = after.range.upperBound
        }
        return low..<high
    }

    // MARK: Markdown's own form

    /// The text as Markdown can write it: no spaces at the ends of its lines or of marked words.
    func tidied() -> NRichText {
        if isTidy {
            return self
        }
        var out = NRichText()
        var units = trimmedLines()
        for mark in [NRichMarks.bold, .italic, .strike] {
            units = Self.trimmed(units, mark)
        }
        units.forEach { out.append($0) }
        return out
    }

    /// Most text: nothing in it could need a change.
    private var isTidy: Bool {
        guard let first = runs.first?.text.first, let last = runs.last?.text.last else {
            return true
        }
        return !first.isSpace && !last.isSpace && runs.allSatisfy { run in
            run.atom != .lineBreak && run.style.marks.isDisjoint(with: [.bold, .italic, .strike])
                && !run.text.contains(.newline)
        }
    }

    /// One run per character, without the spaces around line breaks and at both ends.
    private func trimmedLines() -> [NRichRun] {
        var out: [NRichRun] = []
        func isBreak(_ run: NRichRun) -> Bool { run.atom == .lineBreak || (run.atom == nil && run.text == [.newline]) }
        func isBlank(_ run: NRichRun) -> Bool {
            run.atom == nil && run.text[0].isBlank && !run.style.marks.contains(.code)
        }
        for run in runs {
            for unit in run.text {
                let one = NRichRun(text: [unit], style: run.style, atom: run.atom)
                if isBreak(one) {
                    while let last = out.last, isBlank(last) {
                        out.removeLast()
                    }
                } else if isBlank(one), out.last.map(isBreak) ?? true {
                    continue
                }
                out.append(one)
            }
        }
        while let last = out.last, isBlank(last) || isBreak(last) {
            out.removeLast()
        }
        return Array(out.drop(while: isBreak))
    }

    private static func trimmed(_ units: [NRichRun], _ mark: NRichMarks) -> [NRichRun] {
        var units = units
        func isSpace(_ index: Int) -> Bool {
            units[index].atom == .lineBreak || (units[index].atom == nil && units[index].text[0].isSpace)
        }
        var index = 0
        while index < units.count {
            guard units[index].style.marks.contains(mark) else {
                index += 1
                continue
            }
            var end = index
            while end < units.count, units[end].style.marks.contains(mark) {
                end += 1
            }
            var (low, high) = (index, end)
            while low < high, isSpace(low) {
                units[low].style.marks.remove(mark)
                low += 1
            }
            while high > low, isSpace(high - 1) {
                units[high - 1].style.marks.remove(mark)
                high -= 1
            }
            index = end
        }
        return units
    }
}
