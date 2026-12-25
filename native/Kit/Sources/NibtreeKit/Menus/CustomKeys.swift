/// The keys someone gave a command, or that it has none now.
public struct CustomKey: Hashable, Sendable, ExpressibleByStringLiteral {
    public static let removed = CustomKey(keys: nil)
    /// Such as "CmdOrCtrl+Shift+K".
    public let keys: String?

    init(keys: String?) {
        self.keys = keys
    }

    public init(stringLiteral keys: String) {
        self.init(keys: keys)
    }
}

/// `keybindings` in `settings.json`.
public typealias CustomKeys = [CommandId: CustomKey]

extension CommandSpec {
    /// The keys it answers to now.
    public func keys(_ custom: CustomKeys) -> String? {
        custom[id].map(\.keys) ?? defaultKeys
    }
}

/// Custom keys as data: the macOS half of `src/lib/commands/shortcutSettings.ts`.
public enum ShortcutSettings {
    /// Reads the value in the file. Unknown commands and keys are dropped, so that no edit by hand breaks another key.
    static func pick(_ value: JSONValue) -> CustomKeys {
        var picked: CustomKeys = [:]
        for (word, keys) in value.fields ?? [:] {
            guard let command = CommandId(rawValue: word) else {
                continue
            }
            if keys == .null {
                picked[command] = .removed
            } else if let text = keys.text, Keybinding(keys: text) != nil {
                picked[command] = CustomKey(keys: SettingValues.trimmed(text))
            }
        }
        return picked
    }

    static func json(_ custom: CustomKeys) -> JSONValue {
        let fields = custom.map { ($0.key.rawValue, $0.value.keys.map(JSONValue.string) ?? .null) }
        return .object(Dictionary(uniqueKeysWithValues: fields))
    }

    /// Keys that macOS owns: they never reach the app, or quit, hide or copy.
    private static let reserved: [(keys: String, reason: String)] = [
        ("Cmd+Q", "macOS uses it to quit"),
        ("Cmd+H", "macOS uses it to hide the app"),
        ("Cmd+Alt+H", "macOS uses it to hide other apps"),
        ("Cmd+M", "macOS uses it to minimize"),
        ("Cmd+Tab", "macOS uses it to switch apps"),
        ("Cmd+Shift+Tab", "macOS uses it to switch apps"),
        ("Cmd+`", "macOS uses it to switch windows"),
        ("Cmd+Space", "macOS uses it for Spotlight"),
        ("Ctrl+Cmd+F", "macOS uses it for full screen"),
        ("Ctrl+Cmd+Q", "macOS uses it to lock the screen"),
        ("Cmd+Shift+3", "macOS uses it for screenshots"),
        ("Cmd+Shift+4", "macOS uses it for screenshots"),
        ("Cmd+Shift+5", "macOS uses it for screenshots"),
        ("Cmd+X", "Cut uses it"),
        ("Cmd+C", "Copy uses it"),
        ("Cmd+V", "Paste uses it"),
    ]

    static func reservedReason(_ binding: Keybinding) -> String? {
        reserved.first { Keybinding(keys: $0.keys) == binding }?.reason
    }

    /// A key that types or moves the caret is no shortcut by itself.
    private static func needsModifier(_ binding: Keybinding) -> Bool {
        !binding.control && !binding.option && !binding.command && KeyNames.functionKey(binding.code) == nil
    }

    /// Why recorded keys cannot be a shortcut.
    public static func problem(_ binding: Keybinding) -> String? {
        if let reason = reservedReason(binding) {
            return "Reserved: \(reason)"
        }
        if needsModifier(binding) {
            return "Add Cmd, Ctrl or Option to this key"
        }
        // One without a name (of the number pad) would be gone after a restart.
        return Keybinding(keys: binding.keys) == nil ? "This key cannot be used for a shortcut" : nil
    }

    /// The custom keys that work, all written the same way. A reserved or bare key from a file is left out, so the
    /// command keeps its usual one.
    public static func usable(_ custom: CustomKeys) -> CustomKeys {
        custom.compactMapValues { key -> CustomKey? in
            guard let keys = key.keys else {
                return CustomKey.removed
            }
            guard let binding = Keybinding(keys: keys), reservedReason(binding) == nil, !needsModifier(binding) else {
                return nil
            }
            return CustomKey(keys: binding.keys)
        }
    }

    /// Gives a command keys, or none. Its usual ones again are no custom keys: they follow a later version.
    public static func setting(_ keys: String?, for command: CommandSpec, in custom: CustomKeys) -> CustomKeys {
        var next = custom
        let isUsual =
            if let keys, let usual = command.defaultKeys {
                Keybinding(keys: keys) != nil && Keybinding(keys: keys) == Keybinding(keys: usual)
            } else {
                keys == nil && command.defaultKeys == nil
            }
        next[command.id] = isUsual ? nil : CustomKey(keys: keys)
        return next
    }

    /// Gives a command the keys and takes them from the ones that have them.
    public static func replacing(
        _ keys: String, for command: CommandSpec, in custom: CustomKeys, takenFrom others: [CommandSpec]
    ) -> CustomKeys {
        others.reduce(setting(keys, for: command, in: custom)) { setting(nil, for: $1, in: $0) }
    }

    /// The other commands that answer to these keys. Any two get in each other's way.
    public static func commands(
        with keys: String, besides command: CommandId? = nil, in custom: CustomKeys,
        of commands: [CommandSpec] = CommandRegistry.commands
    ) -> [CommandSpec] {
        guard let wanted = Keybinding(keys: keys) else {
            return []
        }
        return commands.filter { other in
            other.id != command && other.keys(custom).flatMap { Keybinding(keys: $0) } == wanted
        }
    }

    /// Commands that share keys, each with the others. Two that both have their usual ones are left out: the app has a
    /// few on purpose.
    public static func conflicts(
        _ custom: CustomKeys, of commands: [CommandSpec] = CommandRegistry.commands
    ) -> [CommandId: [CommandSpec]] {
        var byKeys: [Keybinding: [CommandSpec]] = [:]
        for command in commands {
            if let binding = command.keys(custom).flatMap({ Keybinding(keys: $0) }) {
                byKeys[binding, default: []].append(command)
            }
        }
        var conflicts: [CommandId: [CommandSpec]] = [:]
        for group in byKeys.values where group.count > 1 {
            for command in group {
                let others = group.filter { other in
                    other.id != command.id && (custom[command.id] != nil || custom[other.id] != nil)
                }
                conflicts[command.id] = others.isEmpty ? nil : others
            }
        }
        return conflicts
    }
}

extension SettingsStore {
    /// The keys of the settings that count, for tooltips and menus.
    public var customKeys: CustomKeys {
        ShortcutSettings.usable(preferences[Preferences.keybindings])
    }
}
