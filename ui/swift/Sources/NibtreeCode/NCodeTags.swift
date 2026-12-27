/// The tags of a page, by their inks.
enum NCodeTags {
    /// Elements that end by themselves.
    private static let empty: Set = [
        "area", "base", "br", "col", "embed", "hr", "img", "input", "link", "meta", "param", "source", "track", "wbr",
    ]

    /// Where the last tag before a place is that is still open: any, or one with a name.
    static func open(before place: Int, named name: String?, in source: NCodeSource) -> Int? {
        let (units, tones) = (source.slice(0..<place), source.tones(in: 0..<place))
        var tags: [(name: String, place: Int)] = []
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
            let found = String(decoding: units[first..<stop], as: UTF16.self)
            let end = tagEnd(from: stop, units, tones)
            if isClosing {
                if let last = tags.lastIndex(where: { $0.name == found }) {
                    tags.removeSubrange(last...)
                }
            } else if units[max(stop, end - 1)..<min(units.count, end)].first != UInt16(ascii: "/"),
                !empty.contains(found)
            {
                tags.append((found, index))
            }
            index = end
        }
        return tags.last { name == nil || $0.name == name }?.place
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
