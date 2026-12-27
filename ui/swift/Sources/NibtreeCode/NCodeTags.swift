/// The tags of a page, by their inks.
enum NCodeTags {
    /// Elements that end by themselves.
    private static let empty: Set = [
        "area", "base", "br", "col", "embed", "hr", "img", "input", "link", "meta", "param", "source", "track", "wbr",
    ]

    /// A tag: its name, where its `<` is and where its `>`.
    private struct Tag {
        let name: String
        let range: Range<Int>
        let isClosing: Bool
        /// Nothing closes it later.
        let isWhole: Bool
    }

    /// Where the last tag before a place is that is still open: any, or one with a name.
    static func open(before place: Int, named name: String?, in source: NCodeSource) -> Int? {
        stillOpen(in: 0..<place, of: source).last { name == nil || $0.name == name }?.range.lowerBound
    }

    private static func stillOpen(in range: Range<Int>, of source: NCodeSource) -> [Tag] {
        var open: [Tag] = []
        for tag in tags(in: range, of: source) {
            if tag.isClosing {
                if let last = open.lastIndex(where: { $0.name == tag.name }) {
                    open.removeSubrange(last...)
                }
            } else if !tag.isWhole {
                open.append(tag)
            }
        }
        return open
    }

    /// The elements around a tag that is being typed, the innermost first: all, and those that nothing closes, up to
    /// the first that something does (`openTags` of `@codemirror/lang-html`).
    static func open(around typed: Range<Int>, in source: NCodeSource) -> (all: [String], unclosed: [String]) {
        var open = stillOpen(in: 0..<typed.lowerBound, of: source).map { (tag: $0, isClosed: false) }
        let all = open.reversed().map(\.tag.name)
        // What comes later closes some of them, but for tags of its own.
        var (later, depth): ([String], Int) = ([], open.count)
        for tag in tags(in: typed.upperBound..<source.length, of: source) {
            if !tag.isClosing {
                if !tag.isWhole {
                    later.append(tag.name)
                }
            } else if let last = later.lastIndex(of: tag.name) {
                later.removeSubrange(last...)
            } else if let last = open[..<depth].lastIndex(where: { $0.tag.name == tag.name }) {
                open[last].isClosed = true
                (depth, later) = (last, [])
            }
        }
        var unclosed: [String] = []
        for (tag, _) in open.reversed().prefix(while: { !$0.isClosed }) where !unclosed.contains(tag.name) {
            unclosed.append(tag.name)
        }
        return (all, unclosed)
    }

    private static func tags(in range: Range<Int>, of source: NCodeSource) -> [Tag] {
        let (units, tones) = (source.slice(range), source.tones(in: range))
        var tags: [Tag] = []
        var index = 0
        while index + 1 < units.count {
            guard units[index] == UInt16(ascii: "<"), tones[index] != .string, tones[index] != .comment else {
                index += 1
                continue
            }
            let isClosing = units[index + 1] == UInt16(ascii: "/")
            let first = index + (isClosing ? 2 : 1)
            // `<>` of JSX has no name.
            let isBare = first < units.count && units[first] == UInt16(ascii: ">")
            guard isBare || (first < units.count && tones[first] == .tag) else {
                index += 1
                continue
            }
            var stop = first
            while stop < units.count, !units[stop].isSpace, !">/".utf16.contains(units[stop]) {
                stop += 1
            }
            let name = String(decoding: units[first..<stop], as: UTF16.self)
            let end = tagEnd(from: stop, units, tones)
            let isWhole = units[max(stop, end - 1)..<end].first == UInt16(ascii: "/") || empty.contains(name)
            tags.append(
                Tag(
                    name: name, range: range.lowerBound + index..<range.lowerBound + end, isClosing: isClosing,
                    isWhole: isWhole))
            index = end
        }
        return tags
    }

    /// Where the `>` of a tag is, past those in its quotes and braces.
    private static func tagEnd(from start: Int, _ units: [UInt16], _ tones: [NCodeInk.Tone?]) -> Int {
        var (place, depth) = (start, 0)
        while place < units.count {
            if tones[place] != .string, tones[place] != .comment {
                switch units[place] {
                case UInt16(ascii: "{"): depth += 1
                case UInt16(ascii: "}"): depth -= 1
                case UInt16(ascii: ">") where depth <= 0: return place
                default: break
                }
            }
            place += 1
        }
        return place
    }
}
