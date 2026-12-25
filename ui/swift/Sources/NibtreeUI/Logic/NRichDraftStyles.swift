import Foundation

/// What the format toolbar asks the rich editor to do: ui/web's `RichAction` (markdown/richEditor.ts).
public enum NRichAction: String, CaseIterable, Sendable {
    case bold, italic, strikethrough, code, bullet, ordered, task, quote, codeBlock, table
    case heading1, heading2, heading3, paragraph
}

/// Formats: of words, and of whole blocks.
extension NRichDraft {
    mutating func run(_ action: NRichAction) {
        switch action {
        case .bold: toggle(.bold)
        case .italic: toggle(.italic)
        case .strikethrough: toggle(.strike)
        case .code: toggle(.code)
        case .bullet: toggle(NRichList.bullets)
        case .ordered: toggle(NRichList.numbers)
        case .task: toggle(NRichList.tasks)
        case .quote: toggleQuote()
        case .codeBlock: toggleCode()
        case .table: insertTable()
        case .heading1: toggleHeading(1)
        case .heading2: toggleHeading(2)
        case .heading3: toggleHeading(3)
        case .paragraph: setKind(.paragraph)
        }
    }

    // MARK: Words

    /// The selected part of each block it touches, code left out.
    private var parts: [(block: Int, range: Range<Int>)] {
        touched.compactMap { index in
            let block = document.blocks[index]
            let low = index == selection.low.block ? selection.low.offset : 0
            let high = index == selection.high.block ? selection.high.offset : block.text.length
            return block.isCode || low >= high ? nil : (index, low..<high)
        }
    }

    /// Turns a mark on, or off when all of the selection has it. With nothing selected it is for the next words.
    mutating func toggle(_ mark: NRichMarks) {
        func change(_ style: inout NRichStyle, _ isOn: Bool) {
            if !isOn {
                style.marks.remove(mark)
            } else if mark == .code {
                // Code has no other marks.
                style.marks = style.marks.intersection(.raw).union(.code)
            } else if !style.marks.contains(.code) {
                style.marks.insert(mark)
            }
        }
        if selection.isEmpty {
            if !current.isCode, !current.isAtom {
                var style = typing ?? current.text.typingStyle(at: caret.offset)
                change(&style, !style.marks.contains(mark))
                typing = style
            }
            return
        }
        let parts = parts
        let isOn = !parts.allSatisfy { part in
            document.blocks[part.block].text.slice(part.range).runs.allSatisfy { $0.style.marks.contains(mark) }
        }
        for part in parts {
            document.blocks[part.block].text.restyle(part.range) { change(&$0, isOn) }
        }
    }

    /// Links the selection to `address`, or takes away the link the caret is in.
    mutating func toggleLink(_ address: String) {
        if current.isCode || current.isAtom {
            return
        }
        let spot = selection.low
        let first = selection.isEmpty ? caret.offset : spot.offset
        if let range = document.blocks[spot.block].text.linkRange(at: first) {
            document.blocks[spot.block].text.restyle(range) { $0.link = nil }
            return
        }
        if selection.isEmpty {
            var style = typing ?? current.text.typingStyle(at: caret.offset)
            style.link = NRichLink(address: address)
            typing = style
        }
        for part in parts {
            document.blocks[part.block].text.restyle(part.range) { $0.link = NRichLink(address: address) }
        }
    }

    // MARK: Blocks

    /// Gives the touched blocks a kind. Cells and rules stay what they are.
    mutating func setKind(_ kind: NRichBlock.Kind) {
        for index in touched where document.blocks[index].cellDepth == nil && !document.blocks[index].isAtom {
            let wasCode = document.blocks[index].isCode
            document.blocks[index].kind = kind
            if document.blocks[index].isCode, !wasCode {
                document.blocks[index].text = NRichText(document.blocks[index].text.plain)
            }
        }
        selection = NRichSelection(anchor: clamped(selection.anchor), head: clamped(selection.head))
        typing = nil
    }

    private mutating func toggleHeading(_ depth: Int) {
        let isAll = touched.allSatisfy { document.blocks[$0].kind == .heading(depth) }
        setKind(isAll ? .paragraph : .heading(depth))
    }

    private mutating func toggleCode() {
        setKind(touched.allSatisfy { document.blocks[$0].isCode } ? .paragraph : .code(""))
    }

    // MARK: Tables

    /// Three columns and three rows with a row of titles, in place of an empty paragraph or after the block.
    private mutating func insertTable() {
        deleteSelection()
        let index = caret.block
        if current.table != nil {
            return
        }
        let path = current.path
        let table = document.container(.table([.natural, .natural, .natural]))
        var cells: [NRichBlock] = []
        for row in 0..<3 {
            cells += self.row(path + [table], columns: 3, isTitle: row == 0)
        }
        if current.isEmptyParagraph {
            document.blocks.replaceSubrange(index...index, with: cells)
            place(index, 0)
        } else {
            document.blocks.insert(contentsOf: cells, at: index + 1)
            place(index + 1, 0)
        }
    }

    private mutating func row(_ path: [NRichContainer], columns: Int, isTitle: Bool) -> [NRichBlock] {
        let row = document.container(.row)
        return (0..<columns).map { _ in
            let cell = document.container(.cell(isTitle: isTitle))
            return NRichBlock(id: document.newId(), path: path + [row, cell])
        }
    }

    /// Return and Tab in a cell: to the one under it, or the next one. A new row comes after the last.
    mutating func moveCell(down: Bool) {
        let index = caret.block
        guard let depth = current.cellDepth else {
            return
        }
        let row = document.group(index, depth: depth - 1)
        let table = document.group(index, depth: depth - 2)
        let next = down ? index + row.count : index + 1
        if next >= table.upperBound {
            let path = Array(current.path[..<(depth - 1)])
            let cells = self.row(path, columns: row.count, isTitle: false)
            document.blocks.insert(contentsOf: cells, at: table.upperBound)
        }
        choose(next)
    }

    /// Shift+Tab in a cell.
    mutating func moveCellBack() {
        let index = caret.block
        if let depth = current.cellDepth, document.group(index, depth: depth - 2).lowerBound < index {
            choose(index - 1)
        }
    }

    /// Selects all the words of a block.
    private mutating func choose(_ index: Int) {
        place(index, 0)
        selection.head = clamped(NRichSpot(block: index, offset: .max))
    }
}
