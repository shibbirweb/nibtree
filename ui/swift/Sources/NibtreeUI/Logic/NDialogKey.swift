import Foundation

/// What a key pressed in a dialog does (`logic/dialogKeys.ts`): Escape closes it, Cmd+Return (Ctrl+Return) submits it,
/// and with `enterSubmits` a plain Return in a one-line field submits it too.
enum NDialogKey: Equatable, Sendable {
    case escape
    case enter

    enum Action: Equatable, Sendable {
        case close, submit
    }

    /// The keys held with it: Command or Control, and Option or Shift.
    struct Held: Equatable, Sendable {
        var command = false
        var other = false
    }

    struct Options: Equatable, Sendable {
        var dismissible = true
        var canSubmit = false
        var enterSubmits = false
        /// A plain Return submits while no text has the keyboard.
        var returnSubmits = false
        /// The keyboard is in a one-line text field.
        var inLineField = false
        /// It is in any text, one that is only selected too.
        var inText = false
    }

    /// Virtual key codes, the same on every keyboard layout; nil for a key a dialog does not use.
    init?(code: UInt16) {
        switch code {
        case 53: self = .escape
        case 36, 76: self = .enter
        default: return nil
        }
    }

    func action(held: Held, options: Options) -> Action? {
        switch self {
        case .escape:
            return options.dismissible ? .close : nil
        case .enter:
            guard options.canSubmit else {
                return nil
            }
            if held.command {
                return .submit
            }
            let submits = options.enterSubmits && options.inLineField || options.returnSubmits && !options.inText
            return !held.other && submits ? .submit : nil
        }
    }

    /// Whether a key typed with Command or Control would be one of the app's shortcuts, which an urgent dialog keeps
    /// from it. Editing text (copy, paste, undo, moving and deleting) and the system's own (quit, hide, minimize, the
    /// next window) still work. `typed` is the key without its modifiers.
    static func isShortcut(typed: String, command: Bool, control: Bool) -> Bool {
        guard command || control, let scalar = typed.lowercased().unicodeScalars.first else {
            return false
        }
        let deletes = scalar.value == 0x7F || scalar.value == 0x08
        // AppKit's private characters for the arrows, Home, End and the other keys without a letter.
        let moves = (0xF700...0xF8FF).contains(scalar.value)
        if deletes || moves {
            return false
        }
        if command {
            return !"acvxzqhm`".unicodeScalars.contains(scalar)
        }
        // Control with a letter moves the caret, as in every macOS text field.
        return !("a"..."z").contains(scalar)
    }
}
