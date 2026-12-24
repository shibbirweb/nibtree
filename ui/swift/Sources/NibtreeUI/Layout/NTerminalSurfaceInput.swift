import AppKit

/// The terminal's keys and clipboard.
extension NTerminalSurfaceView {
    static func modifiers(_ flags: NSEvent.ModifierFlags) -> NTerminalKey.Modifiers {
        var modifiers: NTerminalKey.Modifiers = []
        if flags.contains(.shift) {
            modifiers.insert(.shift)
        }
        if flags.contains(.option) {
            modifiers.insert(.option)
        }
        if flags.contains(.control) {
            modifiers.insert(.control)
        }
        return modifiers
    }

    override func keyDown(with event: NSEvent) {
        if terminal.onkey?(event) == true {
            return
        }
        guard !event.modifierFlags.contains(.command) else {
            super.keyDown(with: event)
            return
        }
        NSCursor.setHiddenUntilMouseMoves(true)
        guard marked.isEmpty else {
            interpretKeyEvents([event])
            return
        }
        let modifiers = Self.modifiers(event.modifierFlags)
        if let key = NTerminalKey(code: event.keyCode) {
            if modifiers == .shift, key == .pageUp || key == .pageDown {
                let page = max(1, terminal.rows - 1)
                scroll(by: key == .pageUp ? -page : page)
            } else {
                terminal.input(key.text(modifiers, applicationCursor: terminal.core.modes.applicationCursor))
            }
            return
        }
        if modifiers.contains(.control), !modifiers.contains(.option),
            let text = NTerminalKey.control(event.charactersIgnoringModifiers ?? "")
        {
            terminal.input(text)
            return
        }
        interpretKeyEvents([event])
    }

    /// Keys that mean a command to a text field, such as Control and a letter without a code, do nothing here.
    override func doCommand(by selector: Selector) {}

    override func becomeFirstResponder() -> Bool {
        focused(true)
        return super.becomeFirstResponder()
    }

    override func resignFirstResponder() -> Bool {
        focused(false)
        return super.resignFirstResponder()
    }

    /// Told on a later turn: the keyboard can move while SwiftUI updates its views.
    private func focused(_ isFocused: Bool) {
        needsDisplay = true
        guard terminal.core.modes.focus else {
            return
        }
        Task { @MainActor [weak self] in
            self?.terminal.oninput?(isFocused ? "\u{1B}[I" : "\u{1B}[O")
        }
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        let center = NotificationCenter.default
        for name in [NSWindow.didBecomeKeyNotification, NSWindow.didResignKeyNotification] {
            center.removeObserver(self, name: name, object: nil)
            if let window {
                center.addObserver(self, selector: #selector(windowTurned), name: name, object: window)
            }
        }
    }

    @objc private func windowTurned() {
        needsDisplay = true
    }

    // MARK: The clipboard

    @objc func copy(_ sender: Any?) {
        let text = terminal.selectedText
        guard !text.isEmpty else {
            return
        }
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
    }

    @objc func paste(_ sender: Any?) {
        if let text = NSPasteboard.general.string(forType: .string) {
            terminal.paste(text)
        }
    }

    override func selectAll(_ sender: Any?) { terminal.selectAll() }

    override func menu(for event: NSEvent) -> NSMenu? {
        let menu = NSMenu()
        if !terminal.selectedText.isEmpty {
            menu.addItem(withTitle: "Copy", action: #selector(copy(_:)), keyEquivalent: "")
        }
        menu.addItem(withTitle: "Paste", action: #selector(paste(_:)), keyEquivalent: "")
        return menu
    }
}

/// Typed words and input methods. The text before the cursor is the program's, so there is none to change here.
extension NTerminalSurfaceView: @preconcurrency NSTextInputClient {
    /// AppKit's code points for keys without a character.
    private static let keyScalars: ClosedRange<UInt32> = 0xF700...0xF8FF

    private static func words(_ string: Any) -> String {
        (string as? NSAttributedString)?.string ?? string as? String ?? ""
    }

    func insertText(_ string: Any, replacementRange: NSRange) {
        marked = ""
        let words = Self.words(string)
        if !words.unicodeScalars.contains(where: { Self.keyScalars.contains($0.value) }) {
            terminal.input(words)
        }
    }

    func setMarkedText(_ string: Any, selectedRange: NSRange, replacementRange: NSRange) {
        marked = Self.words(string)
    }

    func unmarkText() {
        marked = ""
    }

    func selectedRange() -> NSRange { NSRange(location: 0, length: 0) }

    func markedRange() -> NSRange {
        marked.isEmpty
            ? NSRange(location: NSNotFound, length: 0) : NSRange(location: 0, length: marked.utf16.count)
    }

    func hasMarkedText() -> Bool { !marked.isEmpty }

    func attributedSubstring(forProposedRange range: NSRange, actualRange: NSRangePointer?) -> NSAttributedString? {
        nil
    }

    func validAttributesForMarkedText() -> [NSAttributedString.Key] { [] }

    /// The candidates of an input method open at the cursor.
    func firstRect(forCharacterRange range: NSRange, actualRange: NSRangePointer?) -> NSRect {
        guard let window, let box = look.cursorBox else {
            return .zero
        }
        return window.convertToScreen(convert(box, to: nil))
    }

    func characterIndex(for point: NSPoint) -> Int { NSNotFound }
}

/// What VoiceOver reads.
extension NTerminalSurfaceView {
    override func accessibilityValue() -> Any? { terminal.text }

    override func accessibilitySelectedText() -> String? { terminal.selectedText }
}
