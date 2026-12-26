/// A row of Settings > Keyboard Shortcuts, which part 53 shows (`shortcutRows` in `shortcutSettings.ts`).
public struct ShortcutRow: Hashable, Sendable {
    public let command: CommandSpec
    public let keys: String?
    /// "⇧⌘P".
    public let keysText: String?
    public let defaultText: String?
    public let isChanged: Bool
    /// The labels of the others with the same keys.
    public let conflicts: [String]

    public struct Filter: Hashable, Sendable {
        /// Words to find in the label, the command's id and the keys.
        public var query = ""
        /// Keys someone pressed to look for; `query` does not count then.
        public var keys: Keybinding?
        public var changedOnly = false

        public init(query: String = "", keys: Keybinding? = nil, changedOnly: Bool = false) {
            self.query = query
            self.keys = keys
            self.changedOnly = changedOnly
        }
    }

    /// In the order of the menus.
    public static func rows(
        _ custom: CustomKeys, _ filter: Filter = Filter(), of commands: [CommandSpec] = CommandRegistry.commands
    ) -> [ShortcutRow] {
        let conflicts = ShortcutSettings.conflicts(custom, of: commands)
        return commands.compactMap { command in
            let keys = command.keys(custom)
            let row = ShortcutRow(
                command: command, keys: keys, keysText: keys.map(KeyText.symbols),
                defaultText: command.defaultKeys.map(KeyText.symbols), isChanged: custom[command.id] != nil,
                conflicts: (conflicts[command.id] ?? []).map(\.label))
            return row.fits(filter) ? row : nil
        }
    }

    private func fits(_ filter: Filter) -> Bool {
        if filter.changedOnly, !isChanged {
            return false
        }
        if let wanted = filter.keys {
            return keys.flatMap { Keybinding(keys: $0) } == wanted
        }
        return SearchWords.isIn("\(command.label) \(command.id.rawValue) \(keysText ?? "")", filter.query)
    }
}

enum SearchWords {
    /// Whether every word of a query is in a text, whatever the case.
    static func isIn(_ text: String, _ query: String) -> Bool {
        let place = text.lowercased()
        return query.lowercased().split(whereSeparator: \.isWhitespace).allSatisfy { place.contains($0) }
    }
}
