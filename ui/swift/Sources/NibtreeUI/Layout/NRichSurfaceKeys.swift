import AppKit

/// The keys of the rich editor: macOS's own for moving and deleting, and ui/web's shortcuts for formats.
extension NRichSurface {
    private static let returnKeys: Set<UInt16> = [36, 76]
    private static let markdown = NSPasteboard.PasteboardType("net.daringfireball.markdown")

    override func keyDown(with event: NSEvent) {
        if model.key(event) {
            return
        }
        if Self.returnKeys.contains(event.keyCode), event.modifierFlags.contains(.shift), model.marked == nil {
            model.edit { $0.breakLine() }
            return
        }
        NSCursor.setHiddenUntilMouseMoves(true)
        interpretKeyEvents([event])
    }

    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        guard hasKeyboard, event.type == .keyDown else {
            return super.performKeyEquivalent(with: event)
        }
        return model.key(event) || shortcut(event) || super.performKeyEquivalent(with: event)
    }

    private func shortcut(_ event: NSEvent) -> Bool {
        let flags = event.modifierFlags.intersection([.command, .shift, .option, .control])
        guard flags.contains(.command), !flags.contains(.control), model.marked == nil else {
            return false
        }
        let key = event.charactersIgnoringModifiers?.lowercased() ?? ""
        switch (flags.contains(.shift), flags.contains(.option)) {
        case (false, false): return plain(key)
        case (true, false): return shifted(key, event.keyCode)
        case (false, true): return heading(event.keyCode)
        case (true, true): return false
        }
    }

    private func plain(_ key: String) -> Bool {
        switch key {
        case "b": run(.bold)
        case "i": run(.italic)
        case "e": run(.code)
        case "z": model.undo()
        default: return false
        }
        return true
    }

    /// Shift changes the digits, so they go by their keys: 7, 8 and 9.
    private func shifted(_ key: String, _ code: UInt16) -> Bool {
        switch (key, code) {
        case ("z", _): model.redo()
        case ("s", _): run(.strikethrough)
        case ("b", _): run(.quote)
        case (_, 26): run(.ordered)
        case (_, 28): run(.bullet)
        case (_, 25): run(.task)
        default: return false
        }
        return true
    }

    /// Option changes letters and digits too: 0, 1, 2, 3 and C.
    private func heading(_ code: UInt16) -> Bool {
        switch code {
        case 29: run(.paragraph)
        case 18: run(.heading1)
        case 19: run(.heading2)
        case 20: run(.heading3)
        case 8: run(.codeBlock)
        default: return false
        }
        return true
    }

    private func run(_ action: NRichAction) {
        model.edit { $0.run(action) }
    }

    // MARK: Moving

    private func move(_ spot: NRichSpot, selects: Bool) {
        goal = nil
        go(to: spot, selects: selects)
    }

    private func go(to spot: NRichSpot, selects: Bool) {
        let spot = model.draft.settled(spot)
        model.select(
            selects ? NRichSelection(anchor: model.draft.selection.anchor, head: spot) : NRichSelection(spot))
    }

    /// Left and Right with something selected go to its end.
    private func step(_ step: NRichDraft.Step, forward: Bool, selects: Bool = false) {
        let draft = model.draft
        if !selects, !draft.selection.isEmpty, step == .character {
            move(forward ? draft.selection.high : draft.selection.low, selects: false)
            return
        }
        move(forward ? draft.next(draft.caret, by: step) : draft.previous(draft.caret, by: step), selects: selects)
    }

    private func row(down: Bool, selects: Bool = false) {
        let draft = model.draft
        guard let geometry = model.geometry, let caret = geometry.caret(draft.caret) else {
            return
        }
        let aim = goal ?? caret.minX
        let edge = down ? draft.all.high : draft.all.low
        go(to: geometry.spot(from: draft.caret, x: aim, down: down) ?? edge, selects: selects)
        goal = aim
    }

    private func end(first: Bool, selects: Bool = false) {
        if let ends = model.geometry?.ends(model.draft.caret) {
            move(first ? ends.first : ends.last, selects: selects)
        }
    }

    private func edge(first: Bool, selects: Bool = false) {
        move(first ? model.draft.all.low : model.draft.all.high, selects: selects)
    }

    private func paragraph(first: Bool, selects: Bool = false) {
        let whole = model.draft.whole(model.draft.caret.block)
        move(first ? whole.low : whole.high, selects: selects)
    }

    override func moveLeft(_ sender: Any?) { step(.character, forward: false) }
    override func moveRight(_ sender: Any?) { step(.character, forward: true) }
    override func moveBackward(_ sender: Any?) { step(.character, forward: false) }
    override func moveForward(_ sender: Any?) { step(.character, forward: true) }
    override func moveLeftAndModifySelection(_ sender: Any?) { step(.character, forward: false, selects: true) }
    override func moveRightAndModifySelection(_ sender: Any?) { step(.character, forward: true, selects: true) }
    override func moveWordLeft(_ sender: Any?) { step(.word, forward: false) }
    override func moveWordRight(_ sender: Any?) { step(.word, forward: true) }
    override func moveWordLeftAndModifySelection(_ sender: Any?) { step(.word, forward: false, selects: true) }
    override func moveWordRightAndModifySelection(_ sender: Any?) { step(.word, forward: true, selects: true) }
    override func moveUp(_ sender: Any?) { row(down: false) }
    override func moveDown(_ sender: Any?) { row(down: true) }
    override func moveUpAndModifySelection(_ sender: Any?) { row(down: false, selects: true) }
    override func moveDownAndModifySelection(_ sender: Any?) { row(down: true, selects: true) }
    override func moveToBeginningOfLine(_ sender: Any?) { end(first: true) }
    override func moveToEndOfLine(_ sender: Any?) { end(first: false) }
    override func moveToLeftEndOfLine(_ sender: Any?) { end(first: true) }
    override func moveToRightEndOfLine(_ sender: Any?) { end(first: false) }
    override func moveToLeftEndOfLineAndModifySelection(_ sender: Any?) { end(first: true, selects: true) }
    override func moveToRightEndOfLineAndModifySelection(_ sender: Any?) { end(first: false, selects: true) }
    override func moveToBeginningOfLineAndModifySelection(_ sender: Any?) { end(first: true, selects: true) }
    override func moveToEndOfLineAndModifySelection(_ sender: Any?) { end(first: false, selects: true) }
    override func moveToBeginningOfParagraph(_ sender: Any?) { paragraph(first: true) }
    override func moveToEndOfParagraph(_ sender: Any?) { paragraph(first: false) }
    override func moveParagraphBackwardAndModifySelection(_ sender: Any?) { paragraph(first: true, selects: true) }
    override func moveParagraphForwardAndModifySelection(_ sender: Any?) { paragraph(first: false, selects: true) }
    override func moveToBeginningOfDocument(_ sender: Any?) { edge(first: true) }
    override func moveToEndOfDocument(_ sender: Any?) { edge(first: false) }
    override func moveToBeginningOfDocumentAndModifySelection(_ sender: Any?) { edge(first: true, selects: true) }
    override func moveToEndOfDocumentAndModifySelection(_ sender: Any?) { edge(first: false, selects: true) }

    override func selectAll(_ sender: Any?) {
        goal = nil
        model.select(model.draft.all)
    }

    // MARK: Changing

    override func insertNewline(_ sender: Any?) {
        goal = nil
        model.edit { draft in
            draft.deleteSelection()
            if !draft.applyRulesBeforeReturn() {
                draft.breakBlock()
            }
        }
    }

    override func insertLineBreak(_ sender: Any?) { model.edit { $0.breakLine() } }

    override func insertTab(_ sender: Any?) { tab(back: false) }

    override func insertBacktab(_ sender: Any?) { tab(back: true) }

    /// In a cell to the next one, in a list a level deeper, in code a tab, and elsewhere out of the editor.
    private func tab(back: Bool) {
        goal = nil
        let block = model.draft.current
        if block.cellDepth != nil {
            model.edit { draft in
                if back {
                    draft.moveCellBack()
                } else {
                    draft.moveCell(down: false)
                }
            }
        } else if block.itemDepth != nil, !block.isCode {
            model.edit { $0.shiftItems(deeper: !back) }
        } else if block.isCode, !back {
            model.edit(.typing) { $0.type("\t") }
        } else if back {
            window?.selectPreviousKeyView(self)
        } else {
            window?.selectNextKeyView(self)
        }
    }

    private func delete(from start: NRichSpot) {
        goal = nil
        model.edit(.deleting) { $0.deleteBackward(from: start) }
    }

    private func delete(to end: NRichSpot) {
        goal = nil
        model.edit(.deleting) { $0.deleteForward(to: end) }
    }

    private func delete(_ step: NRichDraft.Step, forward: Bool) {
        let draft = model.draft
        if forward {
            delete(to: draft.next(draft.caret, by: step))
        } else {
            delete(from: draft.previous(draft.caret, by: step))
        }
    }

    override func deleteBackward(_ sender: Any?) { delete(.character, forward: false) }
    override func deleteForward(_ sender: Any?) { delete(.character, forward: true) }
    override func deleteWordBackward(_ sender: Any?) { delete(.word, forward: false) }
    override func deleteWordForward(_ sender: Any?) { delete(.word, forward: true) }

    override func deleteToBeginningOfLine(_ sender: Any?) {
        if let ends = model.geometry?.ends(model.draft.caret) {
            delete(from: ends.first)
        }
    }

    override func deleteToEndOfLine(_ sender: Any?) {
        if let ends = model.geometry?.ends(model.draft.caret) {
            delete(to: ends.last)
        }
    }

    // MARK: The clipboard

    @objc func copy(_ sender: Any?) {
        let blocks = model.draft.selected
        guard !blocks.isEmpty else {
            return
        }
        let plain = blocks.map { block in
            if case .html(let text) = block.kind {
                return text
            }
            return block.text.plain
        }.joined(separator: "\n")
        let tops = NRichDocument(blocks).tops
        let board = NSPasteboard.general
        board.clearContents()
        board.setString(plain, forType: .string)
        board.setString(NRichWriter.write(tops), forType: Self.markdown)
    }

    @objc func cut(_ sender: Any?) {
        copy(sender)
        model.edit { draft in
            if draft.selection.isEmpty, draft.current.isAtom {
                draft.remove(draft.caret.block)
            } else {
                draft.deleteSelection()
            }
        }
    }

    @objc func paste(_ sender: Any?) {
        goal = nil
        let board = NSPasteboard.general
        if let markdown = board.string(forType: Self.markdown) {
            model.edit { $0.paste(NRichReader.read(markdown).document.blocks) }
        } else if let text = board.string(forType: .string) {
            model.edit { $0.paste(text) }
        }
    }

    @objc func undo(_ sender: Any?) { model.undo() }

    @objc func redo(_ sender: Any?) { model.redo() }

    override func menu(for event: NSEvent) -> NSMenu? {
        let menu = NSMenu()
        menu.addItem(withTitle: "Cut", action: #selector(cut(_:)), keyEquivalent: "")
        menu.addItem(withTitle: "Copy", action: #selector(copy(_:)), keyEquivalent: "")
        menu.addItem(withTitle: "Paste", action: #selector(paste(_:)), keyEquivalent: "")
        return model.isEditable ? menu : nil
    }
}
