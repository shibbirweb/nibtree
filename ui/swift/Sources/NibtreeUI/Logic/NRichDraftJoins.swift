/// Backspace and Delete.
extension NRichDraft {
    mutating func deleteBackward(from start: NRichSpot) {
        if !selection.isEmpty {
            deleteSelection()
        } else if current.isAtom {
            remove(caret.block)
        } else if caret.offset > 0 {
            selection = NRichSelection(anchor: start, head: caret)
            deleteSelection()
        } else {
            joinBackward()
        }
    }

    mutating func deleteForward(to end: NRichSpot) {
        let index = caret.block
        if !selection.isEmpty {
            deleteSelection()
        } else if current.isAtom {
            remove(index)
        } else if caret.offset < current.text.length {
            selection = NRichSelection(anchor: caret, head: end)
            deleteSelection()
        } else if index + 1 < document.blocks.count {
            let next = document.blocks[index + 1]
            if next.isAtom {
                place(index + 1, 0)
            } else if next.table == nil, current.table == nil {
                merge(index + 1)
            }
        }
    }

    /// Backspace at the start of a block: out of its list or quote, or into the block before.
    private mutating func joinBackward() {
        let index = caret.block
        let block = current
        if block.isCode {
            if block.text.isEmpty {
                document.blocks[index].kind = .paragraph
            }
            return
        }
        if let last = block.path.last {
            let group = document.group(index, depth: block.path.count - 1)
            if last.isCell {
                return
            }
            if last.isItem, group.lowerBound == index {
                let list = document.group(index, depth: block.path.count - 2)
                if list.lowerBound == index {
                    outdent(index)
                    return
                }
            } else if last.kind == .quote, group.lowerBound == index {
                document.blocks[index].path.removeLast()
                return
            }
        }
        guard index > 0 else {
            document.blocks[index].kind = .paragraph
            return
        }
        let before = document.blocks[index - 1]
        if before.isAtom {
            if block.isEmptyParagraph {
                remove(index)
            }
            place(index - 1, 0)
        } else if before.table != nil {
            if block.isEmptyParagraph {
                remove(index)
            }
            place(index - 1, before.text.length)
        } else {
            merge(index)
        }
    }

    /// Puts the words of the block at `index` at the end of the one before, and what else is in its item too.
    private mutating func merge(_ index: Int) {
        let block = document.blocks[index]
        let before = document.blocks[index - 1]
        let offset = before.text.length
        if before.isEmptyParagraph, before.path.isEmpty || before.path == block.path {
            document.blocks.remove(at: index - 1)
            place(index - 1, 0)
            return
        }
        if let depth = block.itemDepth, before.path.count > depth,
            before.path[depth - 1].id == block.path[depth - 1].id {
            for other in document.group(index, depth: depth) {
                document.blocks[other].path[depth] = before.path[depth]
            }
        }
        document.blocks[index - 1].text.append(before.isCode ? NRichText(block.text.plain) : block.text)
        document.blocks.remove(at: index)
        place(index - 1, offset)
    }
}
