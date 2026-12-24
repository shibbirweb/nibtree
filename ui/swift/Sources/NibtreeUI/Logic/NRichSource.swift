import Foundation

/// A file's text and the blocks each part of it is, so an edit changes only the text of the blocks it changed: the
/// work of ui/web's rich-markdown-source-reconcile.ts. A changed block keeps its own spelling (`__bold__`, a padded
/// table) when the edit fits in it and reads back right; else it is written anew.
struct NRichSource {
    struct Part {
        /// Its lines as written, with the blank ones after it.
        var text: String
        /// The plain form of what it is.
        let blocks: [NRichBlock]
    }

    /// The longest text an edit is fitted into, in UTF-16 units.
    private static let longest = 8_000

    /// The front matter, and the blank lines before the first block.
    private let lead: String
    private let eol: String
    private(set) var parts: [Part]

    var text: String { lead + parts.map(\.text).joined() }

    init(frontMatter: String, body: String) {
        let (lead, parts) = Self.parts(body)
        self.lead = frontMatter + lead
        self.parts = parts
        eol = Self.lineEnd(body)
    }

    /// The line end most lines have.
    private static func lineEnd(_ text: String) -> String {
        let units = Array(text.utf16)
        let all = units.filter { $0 == .newline }.count
        let long = units.indices.dropFirst().filter { units[$0] == .newline && units[$0 - 1] == 13 }.count
        return long > 0 && 2 * long >= all ? "\r\n" : "\n"
    }

    private static func plain(_ text: String) -> String {
        text.replacingOccurrences(of: "\r\n", with: "\n")
    }

    private static func parts(_ body: String) -> (lead: String, parts: [Part]) {
        let units = Array(body.utf16)
        var lines = [0]
        for index in units.indices {
            // The parser takes a lone return for a line end too.
            let isLone = units[index] == 13 && (index + 1 == units.count || units[index + 1] != .newline)
            if isLone || units[index] == .newline {
                lines.append(index + 1)
            }
        }
        let (document, starts) = NRichReader.read(body)
        let groups = NRichDocument.groups(document.blocks[...], depth: 0)
        guard !starts.isEmpty, groups.count == starts.count else {
            return (body, [])
        }
        let edges = starts.map { $0 < lines.count ? lines[$0] : units.count } + [units.count]
        let parts = groups.indices.map { index in
            Part(
                text: NMarkdownLinks.string(units, edges[index]..<max(edges[index], edges[index + 1])),
                blocks: NRichDocument.plain(document.blocks[groups[index]]))
        }
        return (NMarkdownLinks.string(units, 0..<edges[0]), parts)
    }

    // MARK: Saving

    /// Makes the text say what `document` does.
    mutating func save(_ document: NRichDocument) {
        let tops = document.tops
        var start = 0
        while start < min(parts.count, tops.count), NRichDocument.isSame(parts[start].blocks, tops[start]) {
            start += 1
        }
        var (oldEnd, newEnd) = (parts.count, tops.count)
        while oldEnd > start, newEnd > start, NRichDocument.isSame(parts[oldEnd - 1].blocks, tops[newEnd - 1]) {
            oldEnd -= 1
            newEnd -= 1
        }
        if start == oldEnd, start == newEnd {
            return
        }
        let old = Array(parts[start..<oldEnd])
        let new = Array(tops[start..<newEnd])
        let fileEnd = parts.last.map { Self.trailing($0.text) } ?? eol
        var changed: [Part] = []
        if old.count == new.count {
            for (part, blocks) in zip(old, new) {
                changed += NRichDocument.isSame(part.blocks, blocks) ? [part] : written([part], [blocks])
            }
        } else {
            changed = written(old, new)
        }
        parts.replaceSubrange(start..<oldEnd, with: changed)
        join(from: start, to: start + changed.count)
        if newEnd == tops.count, let last = parts.indices.last {
            // The file ends as it did.
            parts[last].text = Self.withoutEnd(parts[last].text) + fileEnd
        }
    }

    /// The new blocks as parts, each ending like the old one it takes the place of.
    private func written(_ old: [Part], _ new: [[NRichBlock]]) -> [Part] {
        if new.isEmpty {
            return []
        }
        let end = old.last.map { Self.trailing($0.text) } ?? ""
        let source = Self.withoutEnd(Self.plain(old.map(\.text).joined()))
        let words = NRichWriter.write(new)
        if !old.isEmpty,
            let fitted = Self.fitted(source, base: NRichWriter.write(old.map(\.blocks)), next: words),
            let parts = matched(fitted, new, end: end) {
            return parts
        }
        return matched(words, new, end: end)
            ?? new.map { Part(text: restored(NRichWriter.write([$0])) + eol + eol, blocks: $0) }
    }

    /// `text` as parts, when it reads as `blocks`.
    private func matched(_ text: String, _ blocks: [[NRichBlock]], end: String) -> [Part]? {
        let (lead, found) = Self.parts(text)
        guard lead.isEmpty, found.count == blocks.count,
            zip(found, blocks).allSatisfy({ NRichDocument.isSame($0.blocks, $1) })
        else {
            return nil
        }
        return zip(found, blocks).enumerated().map { index, pair in
            Part(text: restored(pair.0.text) + (index == blocks.count - 1 ? end : ""), blocks: pair.1)
        }
    }

    private func restored(_ text: String) -> String {
        eol == "\n" ? text : text.replacingOccurrences(of: "\n", with: eol)
    }

    /// Puts blank lines where a changed part would run into the one next to it.
    private mutating func join(from start: Int, to end: Int) {
        for index in max(1, start)..<max(1, start, min(parts.count, end + 1)) where !stands(index) {
            parts[index - 1].text = Self.withoutEnd(parts[index - 1].text) + eol + eol
        }
    }

    /// Whether the part at `index` and the one before it still are two.
    private func stands(_ index: Int) -> Bool {
        let (before, after) = (parts[index - 1], parts[index])
        if Self.plain(Self.trailing(before.text)).utf8.count > 1 {
            return true
        }
        let found = Self.parts(before.text + after.text).parts
        return found.count == 2 && NRichDocument.isSame(found[0].blocks, before.blocks)
            && NRichDocument.isSame(found[1].blocks, after.blocks)
    }

    /// The line ends at the end of a text.
    private static func trailing(_ text: String) -> String {
        let units = Array(text.utf16)
        let end = units.reversed().prefix { $0 == .newline || $0 == 13 }.count
        return NMarkdownLinks.string(units, (units.count - end)..<units.count)
    }

    private static func withoutEnd(_ text: String) -> String {
        let units = Array(text.utf16)
        let end = units.reversed().prefix { $0 == .newline || $0 == 13 }.count
        return NMarkdownLinks.string(units, 0..<(units.count - end))
    }

    // MARK: Fitting

    /// `source` with the edit that turns `base` into `next`, both written by the library; nil when it has no place.
    static func fitted(_ source: String, base: String, next: String) -> String? {
        if source == base {
            return next
        }
        let (own, from) = (Array(source.utf16), Array(base.utf16))
        guard max(own.count, from.count) <= longest,
            let edit = NSourceEdit.between(from, Array(next.utf16))
        else {
            return nil
        }
        let places = places(of: from, in: own)
        let start: Int
        let end: Int
        if edit.from == edit.to {
            if edit.from == 0 {
                start = 0
            } else if let before = places[edit.from - 1] {
                start = before + 1
            } else if edit.from < from.count, let after = places[edit.from] {
                start = after
            } else {
                return nil
            }
            end = start
        } else {
            guard let first = places[edit.from], let last = places[edit.to - 1] else {
                return nil
            }
            start = first
            end = last + 1
        }
        return NSourceEdit(from: start, to: max(start, end), insert: edit.insert).applied(to: source)
    }

    /// Where each unit of `base` is in `source`, or nil for one it does not have.
    private static func places(of base: [UInt16], in source: [UInt16]) -> [Int?] {
        var removed: Set<Int> = []
        var inserted: Set<Int> = []
        for change in source.difference(from: base) {
            switch change {
            case .remove(let offset, _, _): removed.insert(offset)
            case .insert(let offset, _, _): inserted.insert(offset)
            }
        }
        var places: [Int?] = []
        var spot = 0
        for index in base.indices {
            if removed.contains(index) {
                places.append(nil)
                continue
            }
            while inserted.contains(spot) {
                spot += 1
            }
            places.append(spot)
            spot += 1
        }
        return places
    }
}
