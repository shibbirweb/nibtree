/// Keys pressed together, read from a menu's notation ("CmdOrCtrl+Shift+P") or CodeMirror's ("Mod-Shift-d"): the macOS
/// half of `src/lib/commands/keybinding.ts`. Two that are equal are the same keys, however they were written.
public struct Keybinding: Hashable, Sendable {
    public var control = false
    public var option = false
    public var shift = false
    public var command = false
    /// The place on the keyboard, by the web's name for it ("KeyP", "Backquote", "ArrowUp", "F7").
    public var code: String

    public init(
        code: String, control: Bool = false, option: Bool = false, shift: Bool = false, command: Bool = false
    ) {
        self.code = code
        self.control = control
        self.option = option
        self.shift = shift
        self.command = command
    }

    /// Nil when it is empty, names a key nobody knows, or two.
    public init?(keys: String) {
        var binding = Keybinding(code: "")
        for part in Self.parts(of: SettingValues.trimmed(keys)) {
            switch part.lowercased() {
            case "cmdorctrl", "commandorcontrol", "mod", "cmd", "command", "meta", "super": binding.command = true
            case "ctrl", "control": binding.control = true
            case "alt", "option": binding.option = true
            case "shift": binding.shift = true
            default:
                guard binding.code.isEmpty, let code = KeyNames.code(of: part) else {
                    return nil
                }
                binding.code = code
            }
        }
        guard !binding.code.isEmpty else {
            return nil
        }
        self = binding
    }

    /// The parts around "+", or around "-" when there is no "+". Two of them at the end mean the key itself.
    static func parts(of keys: String) -> [String] {
        let separator: Character = keys.contains("+") ? "+" : "-"
        if keys == String(separator) {
            return [keys]
        }
        if keys.hasSuffix("\(separator)\(separator)") {
            return pieces(keys.dropLast(2), separator) + [String(separator)]
        }
        return pieces(keys[...], separator)
    }

    private static func pieces(_ keys: Substring, _ separator: Character) -> [String] {
        keys.split(separator: separator, omittingEmptySubsequences: false).map { String($0) }
    }

    /// As menus and `settings.json` write it.
    public var keys: String {
        var parts = command ? ["CmdOrCtrl"] : []
        parts += control ? ["Ctrl"] : []
        parts += option ? ["Alt"] : []
        parts += shift ? ["Shift"] : []
        return (parts + [KeyNames.name(of: code)]).joined(separator: "+")
    }

    /// The letter of a key that has one ("p").
    var letter: String? {
        code.count == 4 && code.hasPrefix("Key") ? code.suffix(1).lowercased() : nil
    }
}

/// A key that was pressed.
public struct PressedKey: Hashable, Sendable {
    /// What it types with Command, "p" for example: a layout may have another letter then.
    public let typed: String
    /// Its place and what was held with it.
    public let binding: Keybinding

    public init(typed: String, _ binding: Keybinding) {
        self.typed = typed
        self.binding = binding
    }

    /// Letters count by what is typed, so that they work on other layouts as in other apps. With Option, which changes
    /// the letter, and for every other key its place counts.
    public func matches(_ wanted: Keybinding) -> Bool {
        guard binding.command == wanted.command, binding.control == wanted.control,
            binding.option == wanted.option, binding.shift == wanted.shift
        else {
            return false
        }
        if let letter = wanted.letter, !wanted.option, typed.count == 1 {
            return typed.lowercased() == letter
        }
        return binding.code == wanted.code
    }

    /// Nil for a key that only changes others, such as Shift.
    public var recorded: Keybinding? {
        binding.code.isEmpty || KeyNames.modifiers.contains(binding.code) ? nil : binding
    }
}
