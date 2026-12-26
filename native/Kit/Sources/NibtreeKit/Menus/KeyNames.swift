/// The names of keys: the web's for a place on the keyboard, and a menu's.
enum KeyNames {
    private static let codes: [String: String] = [
        "`": "Backquote", "-": "Minus", "=": "Equal", "[": "BracketLeft", "]": "BracketRight", "\\": "Backslash",
        ";": "Semicolon", "'": "Quote", ",": "Comma", ".": "Period", "/": "Slash", "up": "ArrowUp",
        "down": "ArrowDown", "left": "ArrowLeft", "right": "ArrowRight", "arrowup": "ArrowUp",
        "arrowdown": "ArrowDown", "arrowleft": "ArrowLeft", "arrowright": "ArrowRight", "enter": "Enter",
        "return": "Enter", "escape": "Escape", "esc": "Escape", "tab": "Tab", "space": "Space",
        "backspace": "Backspace", "delete": "Delete", "home": "Home", "end": "End", "pageup": "PageUp",
        "pagedown": "PageDown",
    ]

    /// The others are called what their place is called.
    private static let names: [String: String] = [
        "Backquote": "`", "Minus": "-", "Equal": "=", "BracketLeft": "[", "BracketRight": "]", "Backslash": "\\",
        "Semicolon": ";", "Quote": "'", "Comma": ",", "Period": ".", "Slash": "/", "ArrowUp": "Up",
        "ArrowDown": "Down", "ArrowLeft": "Left", "ArrowRight": "Right",
    ]

    static let modifiers: Set<String> = [
        "ShiftLeft", "ShiftRight", "ControlLeft", "ControlRight", "AltLeft", "AltRight", "MetaLeft", "MetaRight",
    ]

    /// The place of a key a menu names ("P", "`", "Up", "F7"); nil for one nobody knows.
    static func code(of name: String) -> String? {
        if name.utf8.count == 1, let scalar = name.unicodeScalars.first {
            if ("a"..."z").contains(scalar) || ("A"..."Z").contains(scalar) {
                return "Key\(name.uppercased())"
            }
            if ("0"..."9").contains(scalar) {
                return "Digit\(name)"
            }
        }
        if functionKey(name.uppercased()) != nil {
            return name.uppercased()
        }
        return codes[name.lowercased()]
    }

    /// 7 for "F7", up to 24.
    static func functionKey(_ code: String) -> Int? {
        guard code.hasPrefix("F"), let number = Int(code.dropFirst()), (1...24).contains(number),
            code == "F\(number)"
        else {
            return nil
        }
        return number
    }

    static func name(of code: String) -> String {
        if code.utf8.count == 4, code.hasPrefix("Key") {
            return String(code.suffix(1))
        }
        if code.utf8.count == 6, code.hasPrefix("Digit") {
            return String(code.suffix(1))
        }
        return names[code] ?? code
    }
}

/// How macOS shows keys (`src/lib/help/shortcuts.ts`).
public enum KeyText {
    private static let symbolNames: [String: String] = [
        "up": "↑", "down": "↓", "left": "←", "right": "→", "arrowup": "↑", "arrowdown": "↓", "enter": "↩",
        "return": "↩", "escape": "esc", "esc": "esc", "backspace": "⌫", "delete": "⌦", "tab": "⇥", "space": "Space",
        "pageup": "PgUp", "pagedown": "PgDn",
    ]

    private static let wordNames: [String: String] = [
        "up": "Up", "down": "Down", "left": "Left", "right": "Right", "arrowup": "Up", "arrowdown": "Down",
        "enter": "Enter", "return": "Enter", "escape": "Esc", "esc": "Esc", "backspace": "Backspace",
        "delete": "Delete", "tab": "Tab", "space": "Space", "pageup": "PageUp", "pagedown": "PageDown",
    ]

    /// "⇧⌘E" for "CmdOrCtrl+Shift+E".
    public static func symbols(_ keys: String) -> String {
        let (held, key) = split(keys)
        let marks = [held.control ? "⌃" : "", held.option ? "⌥" : "", held.shift ? "⇧" : "", held.command ? "⌘" : ""]
        return marks.joined() + text(key, symbolNames)
    }

    /// "Shift+Cmd+E", for sentences and tooltips.
    public static func words(_ keys: String) -> String {
        let (held, key) = split(keys)
        var parts = held.control ? ["Ctrl"] : []
        parts += held.option ? ["Option"] : []
        parts += held.shift ? ["Shift"] : []
        parts += held.command ? ["Cmd"] : []
        return (parts + [text(key, wordNames)]).joined(separator: "+")
    }

    private static func text(_ key: String, _ names: [String: String]) -> String {
        names[key.lowercased()] ?? (key.count == 1 ? key.uppercased() : key)
    }

    /// The keys held, and the name of the last one, which may be one that is no shortcut (">").
    private static func split(_ keys: String) -> (held: Keybinding, key: String) {
        var held = Keybinding(code: "")
        var key = ""
        for part in Keybinding.parts(of: keys) {
            switch part.lowercased() {
            case "cmdorctrl", "commandorcontrol", "mod", "cmd", "command", "meta", "super": held.command = true
            case "ctrl", "control": held.control = true
            case "alt", "option": held.option = true
            case "shift": held.shift = true
            default: key = part
            }
        }
        return (held, key)
    }
}
