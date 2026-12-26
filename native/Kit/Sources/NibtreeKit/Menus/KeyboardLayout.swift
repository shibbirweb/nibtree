/// What the keys of a keyboard type with nothing else held, by the place of the key: "ß" for "Minus" on a German one.
public struct KeyboardLayout: Hashable, Sendable {
    let characters: [String: String]

    public init(_ characters: [String: String]) {
        self.characters = characters
    }

    /// Asks for each key that has a letter, a digit or a sign on it.
    public init(typed: (_ keyCode: UInt16) -> String?) {
        var characters: [String: String] = [:]
        for (keyCode, code) in KeyCodes.signs {
            characters[code] = typed(keyCode)
        }
        self.init(characters)
    }
}

/// A shortcut as an item of a macOS menu has it: a character, and what is held with it.
public struct MenuKey: Hashable, Sendable {
    public let character: String
    public let binding: Keybinding

    public init(_ binding: Keybinding, on layout: KeyboardLayout) {
        self.binding = binding
        if let character = Self.special(binding.code) {
            self.character = character
        } else if let letter = binding.letter, !binding.option {
            // Letters count by what they type (`PressedKey.matches`).
            character = letter
        } else {
            let typed = layout.characters[binding.code]?.nonEmpty
            character = typed?.lowercased() ?? KeyNames.name(of: binding.code).lowercased()
        }
    }

    /// AppKit's characters for the keys that type none.
    private static func special(_ code: String) -> String? {
        if let number = KeyNames.functionKey(code) {
            return Unicode.Scalar(0xF704 + UInt32(number) - 1).map { String(Character($0)) }
        }
        return specials[code]
    }

    private static let specials: [String: String] = [
        "ArrowUp": "\u{F700}", "ArrowDown": "\u{F701}", "ArrowLeft": "\u{F702}", "ArrowRight": "\u{F703}",
        "Delete": "\u{F728}", "Home": "\u{F729}", "End": "\u{F72B}", "PageUp": "\u{F72C}", "PageDown": "\u{F72D}",
        "Enter": "\r", "Tab": "\t", "Escape": "\u{1B}", "Space": " ", "Backspace": "\u{8}",
    ]
}

/// The numbers macOS has for the places on a keyboard, with the web's names for them.
public enum KeyCodes {
    static let signs: [UInt16: String] = [
        0: "KeyA", 1: "KeyS", 2: "KeyD", 3: "KeyF", 4: "KeyH", 5: "KeyG", 6: "KeyZ", 7: "KeyX", 8: "KeyC", 9: "KeyV",
        10: "IntlBackslash", 11: "KeyB", 12: "KeyQ", 13: "KeyW", 14: "KeyE", 15: "KeyR", 16: "KeyY", 17: "KeyT",
        18: "Digit1", 19: "Digit2", 20: "Digit3", 21: "Digit4", 22: "Digit6", 23: "Digit5", 24: "Equal",
        25: "Digit9", 26: "Digit7", 27: "Minus", 28: "Digit8", 29: "Digit0", 30: "BracketRight", 31: "KeyO",
        32: "KeyU", 33: "BracketLeft", 34: "KeyI", 35: "KeyP", 37: "KeyL", 38: "KeyJ", 39: "Quote", 40: "KeyK",
        41: "Semicolon", 42: "Backslash", 43: "Comma", 44: "Slash", 45: "KeyN", 46: "KeyM", 47: "Period",
        50: "Backquote",
    ]

    private static let others: [UInt16: String] = [
        36: "Enter", 48: "Tab", 49: "Space", 51: "Backspace", 53: "Escape", 54: "MetaRight", 55: "MetaLeft",
        56: "ShiftLeft", 58: "AltLeft", 59: "ControlLeft", 60: "ShiftRight", 61: "AltRight", 62: "ControlRight",
        64: "F17", 65: "NumpadDecimal", 67: "NumpadMultiply", 69: "NumpadAdd", 71: "NumLock", 75: "NumpadDivide",
        76: "NumpadEnter", 78: "NumpadSubtract", 79: "F18", 80: "F19", 81: "NumpadEqual", 82: "Numpad0",
        83: "Numpad1", 84: "Numpad2", 85: "Numpad3", 86: "Numpad4", 87: "Numpad5", 88: "Numpad6", 89: "Numpad7",
        90: "F20", 91: "Numpad8", 92: "Numpad9", 96: "F5", 97: "F6", 98: "F7", 99: "F3", 100: "F8", 101: "F9",
        103: "F11", 105: "F13", 106: "F16", 107: "F14", 109: "F10", 111: "F12", 113: "F15", 115: "Home",
        116: "PageUp", 117: "Delete", 118: "F4", 119: "End", 120: "F2", 121: "PageDown", 122: "F1",
        123: "ArrowLeft", 124: "ArrowRight", 125: "ArrowDown", 126: "ArrowUp",
    ]

    /// Empty for a key the app does not know.
    public static func code(of keyCode: UInt16) -> String {
        signs[keyCode] ?? others[keyCode] ?? ""
    }
}
