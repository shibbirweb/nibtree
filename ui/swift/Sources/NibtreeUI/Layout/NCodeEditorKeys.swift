import AppKit

/// The keys of a live code editor that macOS text views do not have, from CodeMirror's `defaultKeymap`,
/// `historyKeymap` and `indentWithTab`.
extension NCodeEditorText {
    private static let returnKeys: Set<UInt16> = [36, 76]
    private static let up: UInt16 = 126
    private static let down: UInt16 = 125

    private var edits: NCodeEdits {
        let range = selectedRange()
        return NCodeEdits(
            string, selection: range.location..<NSMaxRange(range), language: language, indent: store.indent)
    }

    /// Told on a later turn of the main queue: the window only then says that this has the keyboard, and the app may
    /// change state, which a view update under way must not do.
    override func becomeFirstResponder() -> Bool {
        let isTaken = super.becomeFirstResponder()
        if isTaken, onfocus != nil {
            DispatchQueue.main.async { [weak self] in
                MainActor.assumeIsolated { self?.tellFocus() }
            }
        }
        return isTaken
    }

    private func tellFocus() {
        if window?.firstResponder === self {
            onfocus?()
        }
    }

    override func resignFirstResponder() -> Bool {
        let isLeft = super.resignFirstResponder()
        if isLeft {
            onblur?()
        }
        return isLeft
    }

    override func insertTab(_ sender: Any?) { make(edits.indented()) }

    override func insertBacktab(_ sender: Any?) { make(edits.outdented()) }

    override func insertNewline(_ sender: Any?) { make(edits.newline()) }

    override func insertLineBreak(_ sender: Any?) { make(edits.newline()) }

    /// Option+Up and Option+Down move the selected lines, and with Shift copy them.
    override func keyDown(with event: NSEvent) {
        let flags = event.modifierFlags.intersection([.command, .shift, .option, .control])
        let isArrow = event.keyCode == Self.up || event.keyCode == Self.down
        guard isEditable, isArrow, flags == .option || flags == [.option, .shift], !hasMarkedText() else {
            super.keyDown(with: event)
            return
        }
        let isDown = event.keyCode == Self.down
        make(flags == .option ? edits.moved(down: isDown) : edits.copied(down: isDown))
    }

    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        let flags = event.modifierFlags.intersection([.command, .shift, .option, .control])
        guard event.type == .keyDown, isEditable, window?.firstResponder === self, !hasMarkedText(),
            flags == .command || flags == [.command, .shift]
        else {
            return super.performKeyEquivalent(with: event)
        }
        return shortcut(event, isShifted: flags != .command) || super.performKeyEquivalent(with: event)
    }

    private func shortcut(_ event: NSEvent, isShifted: Bool) -> Bool {
        if Self.returnKeys.contains(event.keyCode), !isShifted {
            make(edits.newline(below: true))
            return true
        }
        switch (event.charactersIgnoringModifiers?.lowercased() ?? "", isShifted) {
        case ("z", false): undo(nil)
        case ("z", true): redo(nil)
        case ("k", true): make(edits.deleted())
        case ("]", false): make(edits.indented())
        case ("[", false): make(edits.outdented())
        case ("/", false): make(edits.commented())
        default: return false
        }
        return true
    }
}
