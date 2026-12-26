import AppKit

/// A key that moves in a list or acts on its row, as a field with the keyboard offers it to its owner
/// (`NSearchField.onKey`): the web's `onkeydown`. Letters never come, nor a key that an input method uses.
public struct NFieldKey: Equatable, Sendable {
    public enum Name: Sendable {
        case up, down, home, end, enter
        /// The key that takes away what is before the caret, called Delete on a Mac's keyboard.
        case backspace
        /// The one that takes away what is after it.
        case delete
    }

    public let name: Name
    public let command: Bool
    public let control: Bool

    public init(_ name: Name, command: Bool = false, control: Bool = false) {
        self.name = name
        self.command = command
        self.control = control
    }

    /// The key behind a command that AppKit's key bindings sent to the text; nil for any other.
    @MainActor
    init?(_ selector: Selector, event: NSEvent?) {
        let press = event?.type == .keyDown ? event : nil
        let flags = press?.modifierFlags ?? []
        // Ctrl+N, Ctrl+P, Ctrl+D and Ctrl+H arrive as the commands of other keys.
        if flags.contains(.control), press?.charactersIgnoringModifiers?.first?.isLetter == true {
            return nil
        }
        let key: Name
        switch selector {
        // With Cmd an arrow goes to an end of the text.
        case #selector(NSResponder.moveUp(_:)), #selector(NSResponder.moveUpAndModifySelection(_:)),
            #selector(NSResponder.moveToBeginningOfDocument(_:)):
            key = .up
        case #selector(NSResponder.moveDown(_:)), #selector(NSResponder.moveDownAndModifySelection(_:)),
            #selector(NSResponder.moveToEndOfDocument(_:)):
            key = .down
        case #selector(NSResponder.scrollToBeginningOfDocument(_:)):
            key = .home
        case #selector(NSResponder.scrollToEndOfDocument(_:)):
            key = .end
        case #selector(NSResponder.insertNewline(_:)), #selector(NSResponder.insertLineBreak(_:)),
            #selector(NSResponder.insertNewlineIgnoringFieldEditor(_:)):
            key = .enter
        case NInputKey.unbound where press?.keyCode == 36 || press?.keyCode == 76:
            key = .enter
        case #selector(NSResponder.deleteBackward(_:)), #selector(NSResponder.deleteToBeginningOfLine(_:)):
            key = .backspace
        case #selector(NSResponder.deleteForward(_:)):
            key = .delete
        default:
            return nil
        }
        let isLine = selector == #selector(NSResponder.deleteToBeginningOfLine(_:))
        self.init(key, command: flags.contains(.command) || isLine, control: flags.contains(.control))
    }
}
