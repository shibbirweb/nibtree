import CoreGraphics
import NibtreeCode

/// One pane of a diff: its rows, and the colored code they show.
@MainActor
final class NDiffPane {
    let rows: [NDiffRow]
    /// Its own text, then each part of the old text that an inline diff shows.
    let texts: [NDiffText]
    let pages: [NCodePage]
    /// The longest line's width.
    let width: CGFloat
    /// The rows in a line that only the other side has lines for.
    let fillers: [Range<Int>]

    init(rows: [NDiffRow], texts: [NDiffText], pages: [NCodePage]) {
        self.rows = rows
        self.texts = texts
        self.pages = pages
        width = pages.map(\.width).max() ?? 0
        var fillers: [Range<Int>] = []
        for (index, row) in rows.enumerated() where row.kind == .filler {
            if let last = fillers.last, last.upperBound == index {
                fillers[fillers.count - 1] = last.lowerBound..<(index + 1)
            } else {
                fillers.append(index..<(index + 1))
            }
        }
        self.fillers = fillers
    }

    /// The lines of its own text, which its numbers count.
    var lineCount: Int { texts[0].starts.count }

    /// Where a row's changed words are, from the left edge of its text.
    func spans(_ row: NDiffRow) -> [(start: CGFloat, end: CGFloat)] {
        guard !row.words.isEmpty else {
            return []
        }
        let columns = texts[row.text].columns(row.line)
        let offsets = pages[row.text].measure(row.line).offsets
        let place = { (unit: Int) in offsets[min(columns?[unit] ?? unit, offsets.count - 1)] }
        return row.words.map { (place($0.lowerBound), place($0.upperBound)) }
    }

    func width(of row: NDiffRow) -> CGFloat { pages[row.text].measure(row.line).offsets.last ?? 0 }
}

/// The panes of a diff, worked out once and shared by every view that shows them.
@MainActor
final class NDiffPanes {
    private struct Key: Hashable {
        let original, modified: String
        let layout: NDiffViewLayout
        let language: NCodeLanguage
    }

    /// CodeMirror colors a removed part on its own, and leaves a longer one plain.
    private static let longestColored = 3000
    /// The panes in use, emptied when their texts pass `limit` characters.
    private static var known: [Key: NDiffPanes] = [:]
    private static var held = 0
    private static let limit = 2_000_000

    /// The fonts changed.
    static func forget() {
        known = [:]
        held = 0
    }

    /// The old text's pane; an inline diff has none.
    let original: NDiffPane?
    let modified: NDiffPane

    static func shared(
        _ original: String, _ modified: String, layout: NDiffViewLayout, language: NCodeLanguage
    ) -> NDiffPanes {
        let key = Key(original: original, modified: modified, layout: layout, language: language)
        if let panes = known[key] {
            return panes
        }
        let size = original.utf8.count + modified.utf8.count
        if held + size > limit {
            known.removeAll()
            held = 0
        }
        let panes = NDiffPanes(key)
        known[key] = panes
        held += size
        return panes
    }

    private init(_ key: Key) {
        let (old, new) = (NDiffText(key.original), NDiffText(key.modified))
        let chunks = NDiffChunk.all(from: old, to: new)
        let page = NCodePage.shared(key.modified, language: key.language)
        guard key.layout == .inline else {
            let rows = NDiffRows.sides(old, new, chunks)
            original = NDiffPane(
                rows: rows.a, texts: [old], pages: [NCodePage.shared(key.original, language: key.language)])
            modified = NDiffPane(rows: rows.b, texts: [new], pages: [page])
            return
        }
        let inline = NDiffRows.inline(old, new, chunks)
        let parts = inline.removed.map { NDiffText(units: Array(old.units[$0])) }
        let pages = parts.map { part in
            // CodeMirror counts the newline after the part too.
            let isShort = part.units.count < Self.longestColored
            return NCodePage.shared(part.string(0..<part.units.count), language: isShort ? key.language : .plain)
        }
        original = nil
        modified = NDiffPane(rows: inline.rows, texts: [new] + parts, pages: [page] + pages)
    }
}
