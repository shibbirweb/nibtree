/// A place in a rich document: a block and a UTF-16 offset in its words. A rule or a piece of HTML only has offset 0,
/// and is chosen when both ends of the selection are there.
struct NRichSpot: Hashable, Comparable, Sendable {
    var block: Int
    var offset: Int

    static func < (one: NRichSpot, other: NRichSpot) -> Bool {
        (one.block, one.offset) < (other.block, other.offset)
    }
}

struct NRichSelection: Hashable, Sendable {
    /// Where it started, and the end that moves.
    var anchor: NRichSpot
    var head: NRichSpot

    init(_ spot: NRichSpot) {
        anchor = spot
        head = spot
    }

    init(anchor: NRichSpot, head: NRichSpot) {
        self.anchor = anchor
        self.head = head
    }

    var isEmpty: Bool { anchor == head }
    var low: NRichSpot { min(anchor, head) }
    var high: NRichSpot { max(anchor, head) }
}

/// A rich document being edited, with its selection. Every change keeps the selection inside of it.
struct NRichDraft: Equatable, Sendable {
    var document: NRichDocument
    var selection = NRichSelection(NRichSpot(block: 0, offset: 0))
    /// The style chosen for the next words, until the caret moves.
    var typing: NRichStyle?

    init(_ document: NRichDocument) {
        self.document = document
    }

    var caret: NRichSpot { selection.head }
    var current: NRichBlock { document.blocks[caret.block] }
    /// The blocks the selection touches.
    var touched: Range<Int> { selection.low.block..<(selection.high.block + 1) }

    mutating func place(_ block: Int, _ offset: Int) {
        selection = NRichSelection(clamped(NRichSpot(block: block, offset: offset)))
        typing = nil
    }

    func clamped(_ spot: NRichSpot) -> NRichSpot {
        let block = min(max(0, spot.block), document.blocks.count - 1)
        return NRichSpot(block: block, offset: min(max(0, spot.offset), document.blocks[block].text.length))
    }

    // MARK: Deleting

    mutating func deleteSelection() {
        if selection.isEmpty {
            return
        }
        let (low, high) = (selection.low, selection.high)
        if low.block == high.block {
            document.blocks[low.block].text.replace(low.offset..<high.offset, with: NRichText())
            place(low.block, low.offset)
            return
        }
        let (first, last) = (document.blocks[low.block], document.blocks[high.block])
        let tables = Set([first.table?.id, last.table?.id].compactMap { $0 })
        var kept: [NRichBlock] = []
        var spot = low
        for index in low.block...high.block {
            var block = document.blocks[index]
            if index == low.block, !block.isAtom {
                block.text = block.text.slice(0..<low.offset)
            } else if index == high.block, !block.isAtom {
                block.text = block.text.slice(high.offset..<max(high.offset, block.text.length))
                if tables.isEmpty, !first.isAtom {
                    // What is left of the last block goes on in the first.
                    kept[0].text.append(first.isCode || block.isCode ? NRichText(block.text.plain) : block.text)
                    continue
                }
            } else if let table = block.table, tables.contains(table.id) {
                // Cells stay, without their words.
                block.text = NRichText()
            } else {
                continue
            }
            kept.append(block)
        }
        if kept.isEmpty {
            kept = [NRichBlock(id: document.newId(), path: first.path)]
        }
        if first.isAtom {
            spot.offset = 0
        }
        document.blocks.replaceSubrange(low.block...high.block, with: kept)
        place(spot.block, spot.offset)
    }

    /// Takes a block away, leaving a place for the caret where it was needed.
    mutating func remove(_ index: Int) {
        let block = document.blocks[index]
        let isNeeded = document.blocks.count == 1
            || block.path.indices.last.map { document.group(index, depth: $0).count == 1 } ?? false
        if isNeeded {
            document.blocks[index].kind = .paragraph
            document.blocks[index].text = NRichText()
        } else {
            document.blocks.remove(at: index)
        }
        place(min(index, document.blocks.count - 1), 0)
    }

    // MARK: Typing

    /// Puts words in place of the selection.
    mutating func insert(_ text: NRichText) {
        deleteSelection()
        if current.isAtom {
            document.blocks[caret.block].kind = .paragraph
        }
        let spot = caret
        let words = current.isCode ? NRichText(text.plain) : text
        document.blocks[spot.block].text.replace(spot.offset..<spot.offset, with: words)
        place(spot.block, spot.offset + words.length)
    }

    /// Types `words` in the style of the ones around them.
    mutating func type(_ words: String) {
        let style = selection.isEmpty ? typing : nil
        deleteSelection()
        insert(NRichText(words, style: style ?? current.text.typingStyle(at: caret.offset)))
        if style?.link != nil {
            // A link's end does not go on by itself.
            typing = style
        }
    }

    /// Shift+Return.
    mutating func breakLine() {
        if current.isCode {
            type("\n")
        } else if current.cellDepth == nil {
            if case .heading = current.kind {
                return
            }
            insert(NRichText(NRichAtom.lineBreak))
        }
    }

    /// Return: a new block, a new item, or out of an empty one.
    mutating func breakBlock() {
        deleteSelection()
        let (index, offset) = (caret.block, caret.offset)
        let block = current
        if block.cellDepth != nil {
            moveCell(down: true)
        } else if block.isAtom {
            let next = NRichBlock(id: document.newId(), path: block.path)
            document.blocks.insert(next, at: index + 1)
            place(index + 1, 0)
        } else if block.isCode {
            let units = block.text.units
            if offset == units.count, units.suffix(2) == [.newline, .newline] {
                // The third Return leaves the code.
                document.blocks[index].text = NRichText(units.dropLast(2))
                document.blocks.insert(NRichBlock(id: document.newId(), path: block.path), at: index + 1)
                place(index + 1, 0)
            } else {
                type("\n")
            }
        } else if block.isEmptyParagraph, block.path.last?.isItem ?? false {
            outdent(index)
        } else if block.isEmptyParagraph, block.path.last?.kind == .quote,
            document.group(index, depth: block.path.count - 1).upperBound == index + 1 {
            document.blocks[index].path.removeLast()
        } else {
            split(index, at: offset)
        }
    }

    private mutating func split(_ index: Int, at offset: Int) {
        let block = document.blocks[index]
        let length = block.text.length
        var next = block
        next.id = document.newId()
        next.text = block.text.slice(offset..<max(offset, length))
        document.blocks[index].text = block.text.slice(0..<offset)
        if offset == length {
            next.kind = .paragraph
        } else if offset == 0 {
            document.blocks[index].kind = .paragraph
        }
        document.blocks.insert(next, at: index + 1)
        if let last = block.path.last, last.isItem {
            // All that comes after in the item goes to the new one.
            let depth = block.path.count - 1
            let rest = (index + 1)..<document.group(index, depth: depth).upperBound
            let item = document.container(.item(isDone: block.task == nil ? nil : false))
            for other in rest {
                document.blocks[other].path[depth] = item
            }
        }
        place(index + 1, 0)
    }
}
