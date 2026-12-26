import AppKit
import SwiftUI

/// A key that a field's owner may use before the field does. One that belongs to an input method never comes here.
enum NInputKey: Equatable {
    case escape
    /// A key that moves in a list or picks from it.
    case list(NListInput)

    /// The key behind a command that AppKit's key bindings sent to the text; nil for one that only edits.
    @MainActor
    init?(_ selector: Selector, event: NSEvent?) {
        let press = event?.type == .keyDown ? event : nil
        let flags = press?.modifierFlags ?? []
        let key: NListInput.Key
        switch selector {
        case #selector(NSResponder.cancelOperation(_:)):
            self = .escape
            return
        case #selector(NSResponder.insertNewline(_:)), #selector(NSResponder.insertLineBreak(_:)),
            #selector(NSResponder.insertNewlineIgnoringFieldEditor(_:)):
            key = .enter
        case Self.unbound where press?.keyCode == 36 || press?.keyCode == 76:
            key = .enter
        case #selector(NSResponder.moveUp(_:)), #selector(NSResponder.moveUpAndModifySelection(_:)):
            key = .step(.up)
        case #selector(NSResponder.moveDown(_:)), #selector(NSResponder.moveDownAndModifySelection(_:)):
            key = .step(.down)
        case #selector(NSResponder.scrollPageUp(_:)), #selector(NSResponder.pageUp(_:)):
            key = .step(.pageUp)
        case #selector(NSResponder.scrollPageDown(_:)), #selector(NSResponder.pageDown(_:)):
            key = .step(.pageDown)
        default:
            return nil
        }
        // Ctrl+N and Ctrl+P arrive as the arrows, but only some lists take them.
        let letter = flags.contains(.control) ? press?.charactersIgnoringModifiers?.first { $0.isLetter } : nil
        self = .list(
            NListInput(
                key: letter.map { .letter($0) } ?? key, shift: flags.contains(.shift),
                command: flags.contains(.command), control: flags.contains(.control), option: flags.contains(.option)))
    }

    /// What AppKit sends for a key with no binding, such as Cmd+Return.
    @MainActor static let unbound = Selector(("noop:"))

    var isEnter: Bool {
        if case .list(let input) = self {
            return input.key == .enter
        }
        return false
    }
}

/// The text field in an `NInputBox`. It draws nothing itself: the canvas under it does, but for the text being typed.
final class NInputBoxField: NSTextField, NSTextFieldDelegate {
    var onInput: ((String) -> Void)?
    var onFocus: ((Bool) -> Void)?
    var onKey: ((NInputKey) -> Bool)?
    /// Hears every key of a list before `onKey`: true when it used the key.
    var onPress: ((NFieldKey) -> Bool)?
    var usesEscape = false
    /// SwiftUI is taking it out of the window.
    var isLeaving = false
    /// Its own, so that undoing in it never changes another field or the editor.
    private let undo = UndoManager()
    /// The look it was given last: setting one again while the user types would take the undo away.
    private var look: (font: NSFont, color: CGColor)?

    override class var cellClass: AnyClass? {
        get { NInputBoxCell.self }
        set {}
    }

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        isBordered = false
        isBezeled = false
        drawsBackground = false
        isEditable = true
        isSelectable = true
        focusRingType = .none
        maximumNumberOfLines = 1
        lineBreakMode = .byClipping
        cell?.wraps = false
        cell?.isScrollable = true
        delegate = self
        undo.tells(self, #selector(undone))
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("not in a nib")
    }

    /// The field whose text is being typed in `window`, if it is one of these.
    static func typed(in window: NSWindow) -> NInputBoxField? {
        (window.firstResponder as? NSTextView)?.delegate as? NInputBoxField
    }

    func forget() {
        onInput = nil
        onFocus = nil
        onKey = nil
        onPress = nil
    }

    func show(_ text: String, font: NSFont, color: CGColor) {
        let editor = currentEditor() as? NSTextView
        if look?.font != font {
            self.font = font
            superview?.needsLayout = true
        }
        if look?.color != color {
            let ink = NSColor(cgColor: color) ?? .labelColor
            textColor = ink
            editor?.textColor = ink
        }
        look = (font, color)
        guard let editor else {
            if stringValue != text {
                stringValue = text
            }
            return
        }
        // Text set from outside, such as a filter that was cleared. What is typed here comes back as it is, and an
        // input method's half finished word stays.
        if editor.string != text, !editor.hasMarkedText() {
            replace(editor, with: text)
        }
    }

    private func replace(_ editor: NSTextView, with text: String) {
        editor.string = text
        undo.removeAllActions()
    }

    override func becomeFirstResponder() -> Bool {
        guard super.becomeFirstResponder() else {
            return false
        }
        if let editor = currentEditor() as? NSTextView {
            editor.allowsUndo = true
            // Branch names and patterns stay as they are typed, as in the web's fields.
            editor.isAutomaticQuoteSubstitutionEnabled = false
            editor.isAutomaticDashSubstitutionEnabled = false
            editor.isAutomaticTextReplacementEnabled = false
            editor.isAutomaticSpellingCorrectionEnabled = false
        }
        onFocus?(true)
        return true
    }

    override func textDidEndEditing(_ notification: Notification) {
        undo.removeAllActions()
        if !isLeaving {
            onFocus?(false)
        }
        super.textDidEndEditing(notification)
    }

    override func textDidChange(_ notification: Notification) {
        super.textDidChange(notification)
        guard let editor = currentEditor() as? NSTextView else {
            return
        }
        if !editor.hasMarkedText(), editor.string.contains(where: \.isNewline) {
            // Pasted lines become one, as in WebKit.
            let caret = editor.selectedRange()
            let line = Self.oneLine(editor.string)
            replace(editor, with: line)
            editor.setSelectedRange(NSRange(location: min(caret.location, (line as NSString).length), length: 0))
        }
        onInput?(editor.string)
    }

    /// AppKit changes the text back without a word to the field.
    @objc private func undone() {
        if let editor = currentEditor() {
            onInput?(editor.string)
        }
    }

    static func oneLine(_ text: String) -> String {
        String(text.map { $0.isNewline ? " " : $0 })
    }

    /// AppKit asks the field for the undo of its editor, which every field of the window shares.
    @objc(undoManagerForTextView:)
    func undoManager(for editor: NSTextView) -> UndoManager? { undo }

    func control(_ control: NSControl, textView: NSTextView, doCommandBy commandSelector: Selector) -> Bool {
        let event = NSApp?.currentEvent
        if let onPress, let press = NFieldKey(commandSelector, event: event), onPress(press) {
            return true
        }
        guard let key = NInputKey(commandSelector, event: event) else {
            return false
        }
        if let onKey, onKey(key) {
            return true
        }
        if key == .escape {
            // For what is around the field, such as a peek panel. Alone it does nothing, not even a beep.
            nextResponder?.tryToPerform(commandSelector, with: self)
            return true
        }
        return key.isEnter
    }
}

extension UndoManager {
    /// Tells `observer` after each undo and redo.
    func tells(_ observer: AnyObject, _ selector: Selector) {
        for name in [Notification.Name.NSUndoManagerDidUndoChange, .NSUndoManagerDidRedoChange] {
            NotificationCenter.default.addObserver(observer, selector: selector, name: name, object: self)
        }
    }
}

/// A cell with nothing to see: the canvas draws the text at rest.
final class NInputBoxCell: NSTextFieldCell {
    override func draw(withFrame cellFrame: NSRect, in controlView: NSView) {}
    override func drawInterior(withFrame cellFrame: NSRect, in controlView: NSView) {}
}
