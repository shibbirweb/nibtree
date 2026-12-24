import Foundation

/// Markdown typed by hand: `# `, `- `, `**bold**` and the like become what they mean once they are complete, as in
/// ui/web's editor. The words are typed first, so one undo brings the marks back.
extension NRichDraft {
    private static let number = NPattern("^\\d{1,9}\\.$")
    private static let fence = NPattern("^```[^\\s`]*$")
    /// Longest first: `**` is not two `*`.
    private static let pairs: [(sign: String, mark: NRichMarks)] = [
        ("**", .bold), ("__", .bold), ("~~", .strike), ("*", .italic), ("_", .italic), ("`", .code),
    ]

    /// The words before the caret in a paragraph, when they are all plain.
    private var lead: String? {
        guard selection.isEmpty, current.kind == .paragraph else {
            return nil
        }
        let before = current.text.slice(0..<caret.offset)
        guard before.runs.count == 1, before.runs[0].atom == nil, before.runs[0].style == NRichStyle() else {
            return nil
        }
        return String(decoding: before.units, as: UTF16.self)
    }

    /// Looks at what `typed` completed. Whether it changed something.
    mutating func applyRules(after typed: String) -> Bool {
        if current.isCode || current.isAtom {
            return false
        }
        if typed == " " {
            return startBlock() || linkAddress(endingAt: caret.offset - 1)
        }
        if typed == "-", lead == "---", current.cellDepth == nil {
            return startRule()
        }
        return ["*", "_", "~", "`"].contains(typed) && closePair()
    }

    /// Return after ``` starts code; after an address it makes a link. Whether Return is used up.
    mutating func applyRulesBeforeReturn() -> Bool {
        if let lead, current.cellDepth == nil, Self.fence.matches(lead), caret.offset == current.text.length {
            startCode(String(lead.dropFirst(3)))
            return true
        }
        if !current.isCode, !current.isAtom {
            _ = linkAddress(endingAt: caret.offset)
        }
        return false
    }

    // MARK: Blocks

    private mutating func startBlock() -> Bool {
        guard current.cellDepth == nil, let lead, lead.hasSuffix(" ") else {
            return false
        }
        let sign = String(lead.dropLast())
        let (index, isItem) = (caret.block, list(caret.block) != nil)
        var change: ((inout NRichDraft) -> Void)?
        switch sign {
        case "#", "##", "###", "####", "#####", "######":
            change = { $0.document.blocks[index].kind = .heading(sign.count) }
        case "-", "*", "+":
            if !isItem {
                change = { $0.toggle(NRichList.bullets) }
            }
        case "***", "___":
            return startRule()
        case "[ ]", "[]", "[x]", "[X]":
            if current.task == nil {
                change = { draft in
                    draft.toggle(NRichList.tasks)
                    if sign.lowercased() == "[x]", let task = draft.current.task {
                        draft.toggleTask(task.item)
                    }
                }
            }
        case ">":
            change = { $0.toggleQuote() }
        default:
            if sign.hasPrefix("```"), Self.fence.matches(sign) {
                startCode(String(sign.dropFirst(3)))
                return true
            }
            if !isItem, Self.number.matches(sign), let start = Int(sign.dropLast()) {
                change = { $0.toggle(NRichList.numbers, start: start) }
            }
        }
        guard let change else {
            return false
        }
        document.blocks[index].text.replace(0..<caret.offset, with: NRichText())
        place(index, 0)
        change(&self)
        return true
    }

    private mutating func startCode(_ language: String) {
        let index = caret.block
        document.blocks[index].text.replace(0..<caret.offset, with: NRichText())
        document.blocks[index].text = NRichText(document.blocks[index].text.plain)
        document.blocks[index].kind = .code(language)
        place(index, 0)
    }

    private mutating func startRule() -> Bool {
        let index = caret.block
        guard caret.offset == current.text.length else {
            return false
        }
        let rule = NRichBlock(id: document.newId(), path: current.path, kind: .rule)
        document.blocks[index].text = NRichText()
        document.blocks.insert(rule, at: index)
        place(index + 1, 0)
        return true
    }

    // MARK: Words

    /// `**words**` before the caret, with a space or nothing before it, becomes bold words.
    private mutating func closePair() -> Bool {
        let units = current.text.units
        let end = caret.offset
        for (sign, mark) in Self.pairs {
            let marks = Array(sign.utf16)
            guard end > 2 * marks.count, Array(units[(end - marks.count)..<end]) == marks else {
                continue
            }
            let close = end - marks.count
            // The words may not have the mark in them.
            var open = close
            while open > 0, units[open - 1] != marks[0], units[open - 1] != .newline {
                open -= 1
            }
            let start = open - marks.count
            guard start >= 0, open < close, Array(units[start..<open]) == marks, !units[open].isSpace,
                !units[close - 1].isSpace, start == 0 || units[start - 1].isSpace,
                current.text.slice(start..<end).runs.allSatisfy({
                    $0.atom == nil && $0.style.marks.isDisjoint(with: [.code, .raw])
                })
            else {
                return false
            }
            var words = current.text.slice(open..<close)
            words.restyle(0..<words.length) { style in
                style.marks = mark == .code ? .code : style.marks.union(mark)
            }
            var next = current.text.typingStyle(at: start)
            next.marks.remove(mark)
            document.blocks[caret.block].text.replace(start..<end, with: words)
            place(caret.block, start + words.length)
            typing = next
            return true
        }
        return false
    }

    /// Links the address that ends at `end`.
    private mutating func linkAddress(endingAt end: Int) -> Bool {
        let units = current.text.units
        guard end > 0, end <= units.count else {
            return false
        }
        var start = end
        while start > 0, !units[start - 1].isSpace, units[start - 1] != 0xFFFC {
            start -= 1
        }
        let word = NMarkdownLinks.string(units, start..<end)
        guard word.contains("://"), NMarkdownLinks.bareLength(word) == end - start,
            current.text.slice(start..<end).runs.allSatisfy({
                $0.style.link == nil && $0.style.marks.isDisjoint(with: [.code, .raw])
            })
        else {
            return false
        }
        let link = NRichLink(address: NMarkdownLinks.normalize(word))
        document.blocks[caret.block].text.restyle(start..<end) { $0.link = link }
        return true
    }

    // MARK: Pasting

    /// The selected blocks, cut to the selection, in their plain form.
    var selected: [NRichBlock] {
        var blocks = Array(document.blocks[touched])
        if selection.isEmpty {
            return blocks.filter(\.isAtom)
        }
        let last = blocks.count - 1
        blocks[last].text = blocks[last].text.slice(0..<selection.high.offset)
        blocks[0].text = blocks[0].text.slice(selection.low.offset..<max(selection.low.offset, blocks[0].text.length))
        if blocks.count == 1 {
            // Words from the middle of a block are only words.
            blocks[0].path = []
        }
        return blocks
    }

    /// Puts plain text in: an address over selected words links them, and each line is a paragraph of its own.
    mutating func paste(_ text: String) {
        let clean = text.replacingOccurrences(of: "\r\n", with: "\n").replacingOccurrences(of: "\r", with: "\n")
        let address = clean.trimmingCharacters(in: .whitespacesAndNewlines)
        if address.contains("://"), NMarkdownLinks.bareLength(address) == address.utf16.count, !current.isCode,
            !current.isAtom {
            if !selection.isEmpty, touched.count == 1 {
                let range = selection.low.offset..<selection.high.offset
                let link = NRichLink(address: NMarkdownLinks.normalize(address))
                document.blocks[caret.block].text.restyle(range) { $0.link = link }
                return
            }
            let style = NRichStyle(link: NRichLink(address: NMarkdownLinks.normalize(address)))
            insert(NRichText(address, style: style))
            return
        }
        deleteSelection()
        if current.isCode {
            type(clean)
            return
        }
        let lines = clean.split(separator: "\n", omittingEmptySubsequences: current.cellDepth == nil)
        if current.cellDepth != nil {
            type(lines.joined(separator: " "))
            return
        }
        for (number, line) in lines.enumerated() {
            if number > 0 {
                breakBlock()
            }
            type(String(line))
        }
    }

    /// Puts copied blocks in at the caret.
    mutating func paste(_ blocks: [NRichBlock]) {
        deleteSelection()
        guard let first = blocks.first else {
            return
        }
        if current.isCode || current.cellDepth != nil {
            type(blocks.map(\.text.plain).joined(separator: current.isCode ? "\n" : " "))
            return
        }
        if blocks.count == 1, first.kind == .paragraph, first.path.isEmpty {
            insert(first.text)
            return
        }
        var ids: [Int: Int] = [:]
        var added: [NRichBlock] = []
        for var block in blocks {
            block.id = document.newId()
            for depth in block.path.indices {
                let known = ids[block.path[depth].id] ?? document.newId()
                ids[block.path[depth].id] = known
                block.path[depth].id = known
            }
            block.path = current.path + block.path
            added.append(block)
        }
        let index = caret.block
        if current.isEmptyParagraph {
            document.blocks.replaceSubrange(index...index, with: added)
            place(index + added.count - 1, .max)
            return
        }
        document.blocks.insert(contentsOf: added, at: index + 1)
        place(index + added.count, .max)
    }
}
