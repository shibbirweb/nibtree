/// Colors YAML the way CodeMirror does on the web: what a word is depends on the columns, so this keeps the lists and
/// maps that are open, as its parser does.
struct NCodeYAML {
    enum Kind {
        case list, map, flowList, flowMap

        var isFlow: Bool { self == .flowList || self == .flowMap }
    }

    struct Block {
        let kind: Kind
        let depth: Int
        /// In a map in braces: before the colon.
        var isKey = false
    }

    let sheet: NCodeSheet
    let end: Int
    var spot: Int
    var blocks: [Block] = []
    /// The colon after the key at hand, or the end of the text for one after a `?`.
    var keyEnd: Int?
    /// A tag or an anchor stood before the key's word, which then has no color.
    var isMarked = false
    /// Nothing was read since the start or `...`, so a `%` starts a directive.
    var isFresh = true

    static func paint(_ sheet: NCodeSheet, _ range: Range<Int>) {
        var page = NCodeYAML(sheet: sheet, range: range)
        while page.spot < page.end {
            page.step()
        }
    }

    private init(sheet: NCodeSheet, range: Range<Int>) {
        self.sheet = sheet
        spot = range.lowerBound
        end = range.upperBound
    }

    // MARK: Units

    func unit(_ index: Int) -> UInt16? { index < end ? sheet.unit(index) : nil }

    func isBreak(_ unit: UInt16?) -> Bool { unit == 10 || unit == 13 }

    func isBlank(_ unit: UInt16?) -> Bool { unit == 32 || unit == 9 }

    /// A space, a line's end or the text's.
    func isGap(_ unit: UInt16?) -> Bool { unit == nil || isBreak(unit) || isBlank(unit) }

    /// `---` or `...` before a space or a line's end.
    func isMarker(_ word: String, at index: Int) -> Bool {
        sheet.has(word, at: index, before: end) && isGap(unit(index + word.utf16.count))
    }

    func skipBlanks(_ start: Int) -> Int {
        sheet.skip(from: start, to: end) { $0 == 32 || $0 == 9 }
    }

    func column(_ index: Int) -> Int {
        var start = index
        while start > 0, !isBreak(sheet.unit(start - 1)) {
            start -= 1
        }
        return index - start
    }

    mutating func take(to stop: Int, _ ink: NCodeInk = .plain) {
        let stop = max(spot + 1, min(stop, end))
        if ink != .plain {
            sheet.mark(spot..<stop, ink)
        }
        spot = stop
        isFresh = false
    }

    // MARK: Lines

    var inFlow: Bool { blocks.last?.kind.isFlow ?? false }

    mutating func step() {
        let next = sheet.unit(spot)
        if (spot == 0 || isBreak(sheet.unit(spot - 1))), !inFlow, startLine() {
            return
        }
        if isBlank(next) || isBreak(next) || next == 0xFEFF {
            spot += 1
        } else if next == UInt16(ascii: "#") {
            sheet.mark(spot..<lineEnd(spot), .comment)
            spot = lineEnd(spot)
        } else if inFlow, flow(next) {
            return
        } else if !inFlow, mark(next) {
            return
        } else {
            literal(next)
        }
    }

    func lineEnd(_ start: Int) -> Int { sheet.skip(from: start, to: end) { $0 != .newline } }

    /// Closes what ends before the line at hand. True when it took something.
    mutating func startLine() -> Bool {
        if isMarker("---", at: spot) || isMarker("...", at: spot) {
            let endsDocument = isMarker("...", at: spot)
            blocks = []
            keyEnd = nil
            take(to: spot + 3, .meta)
            isFresh = endsDocument
            return true
        }
        let start = sheet.skip(from: spot, to: end) { $0 == 32 }
        let first = unit(start)
        if first == nil || isBreak(first) || first == UInt16(ascii: "#") {
            return false
        }
        let depth = start - spot
        while let block = blocks.last {
            let continues = first == UInt16(ascii: "-") && isGap(unit(start + 1))
            guard depth < block.depth || (depth == block.depth && block.kind == .list && !continues) else {
                break
            }
            blocks.removeLast()
        }
        if isFresh, first == UInt16(ascii: "%"), depth == 0 {
            directive()
            return true
        }
        return false
    }

    /// `%YAML 1.2`.
    mutating func directive() {
        take(to: sheet.skip(from: spot, to: end) { !$0.isSpace }, .keyword)
        spot = skipBlanks(spot)
        var stop = spot
        while stop < end, !isBreak(sheet.unit(stop)) {
            if sheet.unit(stop) == UInt16(ascii: "#"), stop == spot || sheet.unit(stop - 1) == 32 {
                break
            }
            stop += 1
        }
        if stop > spot {
            take(to: stop, .string)
        }
        isFresh = true
    }

    // MARK: Lists and maps

    /// `- `, `? `, `:` or the start of a map. False when a value is here.
    mutating func mark(_ next: UInt16) -> Bool {
        let isOne = isGap(unit(spot + 1))
        if next == UInt16(ascii: "-"), isOne {
            open(.list, at: column(spot))
            take(to: spot + 1)
            return true
        }
        if next == UInt16(ascii: "?"), isOne {
            open(.map, at: column(spot))
            take(to: spot + 1)
            (keyEnd, isMarked) = (end, false)
            return true
        }
        if let keyEnd, spot >= keyEnd || (keyEnd == end && next == UInt16(ascii: ":") && isOne) {
            self.keyEnd = nil
            if next == UInt16(ascii: ":") {
                take(to: spot + 1)
                return true
            }
        }
        if next == UInt16(ascii: ":"), isOne {
            take(to: spot + 1)
            return true
        }
        if keyEnd == nil || keyEnd == end, let colon = colonAfterKey() {
            open(.map, at: column(spot))
            (keyEnd, isMarked) = (colon, false)
        }
        return false
    }

    mutating func open(_ kind: Kind, at depth: Int) {
        if blocks.last?.kind != kind || blocks.last?.depth != depth {
            blocks.append(Block(kind: kind, depth: depth))
        }
    }

    /// The signs of a list or a map in brackets.
    mutating func flow(_ next: UInt16) -> Bool {
        let last = blocks.count - 1
        switch next {
        case UInt16(ascii: "]"), UInt16(ascii: "}"):
            // A bracket that was left open inside of these ends with them.
            let kind: Kind = next == UInt16(ascii: "}") ? .flowMap : .flowList
            let open = blocks.lastIndex { $0.kind == kind || !$0.kind.isFlow }
            blocks.removeSubrange((open.map { blocks[$0].kind.isFlow ? $0 : $0 + 1 } ?? last)...)
        case UInt16(ascii: ","):
            blocks[last].isKey = blocks[last].kind == .flowMap
        case UInt16(ascii: "?") where isGap(unit(spot + 1)):
            blocks[last].isKey = true
        case UInt16(ascii: ":") where !isPlainStart(spot, inFlow: true):
            blocks[last].isKey = false
        default: return false
        }
        isMarked = false
        take(to: spot + 1)
        return true
    }

    // MARK: Values

    mutating func literal(_ next: UInt16) {
        switch next {
        case UInt16(ascii: "!"):
            take(to: tagEnd(spot), .type)
            isMarked = true
        case UInt16(ascii: "&"), UInt16(ascii: "*"):
            take(to: anchorEnd(spot), .property)
            isMarked = true
        case UInt16(ascii: "\""), UInt16(ascii: "'"):
            let stop = quoteEnd(spot, isOneLine: false) ?? end
            take(to: stop, isKey(before: stop) ? .property : .string)
            isMarked = false
        case UInt16(ascii: "["), UInt16(ascii: "{"):
            let isMap = next == UInt16(ascii: "{")
            blocks.append(Block(kind: isMap ? .flowMap : .flowList, depth: 0, isKey: isMap))
            isMarked = false
            take(to: spot + 1)
        case UInt16(ascii: "|"), UInt16(ascii: ">"):
            text()
        default:
            let stop = plainEnd(spot, isKey: false, indent: blocks.last?.depth ?? -1)
            let isWord = stop > spot
            take(to: stop, isWord && isKey(before: stop) ? .property : .plain)
            isMarked = false
        }
        if keyEnd == end, next != UInt16(ascii: "!"), next != UInt16(ascii: "&") {
            // What came after a `?`.
            keyEnd = nil
        }
    }

    /// Whether the word at hand, which ends at `stop`, is a key of its own.
    func isKey(before stop: Int) -> Bool {
        guard !isMarked else {
            return false
        }
        guard let block = blocks.last, block.kind.isFlow else {
            return keyEnd.map { spot < $0 } ?? false
        }
        if block.isKey {
            return true
        }
        let next = skipBlanks(stop)
        if block.kind == .flowList, unit(next) == UInt16(ascii: "}") {
            // The web takes it for a part of the map around the open list.
            return true
        }
        return block.kind == .flowList && unit(next) == UInt16(ascii: ":") && !isPlainStart(next, inFlow: true)
    }

    /// `|` or `>` and the lines under it, which are plain.
    mutating func text() {
        let parent = blocks.last?.depth ?? -1
        let header = sheet.skip(from: spot + 1, to: end) {
            $0.isDigit || $0 == UInt16(ascii: "+") || $0 == UInt16(ascii: "-")
        }
        guard !inFlow, isGap(unit(header)) else {
            take(to: spot + 1)
            return
        }
        let digit = (spot + 1..<header).map { sheet.unit($0) }.first { $0.isDigit && $0 != UInt16(ascii: "0") }
        var indent = digit.map { parent + Int($0) - 48 }
        take(to: header, .string)
        spot = skipBlanks(spot)
        if unit(spot) == UInt16(ascii: "#") {
            sheet.mark(spot..<lineEnd(spot), .comment)
        }
        var line = lineEnd(spot) + 1
        while line < end {
            let start = sheet.skip(from: line, to: end) { $0 == 32 }
            if start == line, isMarker("---", at: line) || isMarker("...", at: line) {
                break
            }
            if start < end, !isBreak(sheet.unit(start)) {
                let depth = start - line
                let least = indent ?? max(parent + 1, depth)
                indent = least
                if depth < least {
                    break
                }
            }
            line = lineEnd(start) + 1
        }
        spot = min(line, end)
    }
}
