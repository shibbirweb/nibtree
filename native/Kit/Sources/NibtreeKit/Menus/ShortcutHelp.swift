/// A row of the Shortcuts window.
public struct ShortcutHelpRow: Hashable, Sendable {
    /// What it does.
    public let label: String
    /// Each way to press it, "⇧⌘E" for example.
    public let keys: [String]
    /// Where it works, when not everywhere.
    public let context: String
}

public struct ShortcutHelpSection: Hashable, Sendable {
    public let title: String
    public let rows: [ShortcutHelpRow]
}

/// Help > Keyboard Shortcuts: the menu bar's keys, then the ones no menu shows (`src/lib/help/shortcuts.ts`).
public enum ShortcutHelp {
    /// `custom` are the keys of the settings as they are.
    public static func sections(_ custom: CustomKeys, appName: String = AppInfo.name) -> [ShortcutHelpSection] {
        (menus(custom, appName: appName) + others(custom)).filter { !$0.rows.isEmpty }
    }

    /// Every item with keys, one section for each menu, those of submenus as "Submenu > Item".
    static func menus(_ custom: CustomKeys, appName: String) -> [ShortcutHelpSection] {
        MenuSpec.menus(appName: appName).map { menu in
            ShortcutHelpSection(title: "\(menu.text) menu", rows: rows(menu.entries, custom, path: ""))
        }
    }

    private static func rows(_ entries: [MenuEntry], _ custom: CustomKeys, path: String) -> [ShortcutHelpRow] {
        entries.flatMap { entry -> [ShortcutHelpRow] in
            switch entry {
            case .command(let item):
                guard let keys = custom[item.command].map(\.keys) ?? item.keys else {
                    return []
                }
                let label = path + CommandRegistry.title(item.text)
                return [ShortcutHelpRow(label: label, keys: [KeyText.symbols(keys)], context: "")]
            case .nested(let submenu):
                return rows(submenu.entries, custom, path: "\(path)\(submenu.text) > ")
            case .system, .separator, .recentThings:
                return []
            }
        }
    }

    /// The rows with every word of `query` in their section, label, keys or place.
    public static func filtered(_ sections: [ShortcutHelpSection], by query: String) -> [ShortcutHelpSection] {
        sections.map { section in
            ShortcutHelpSection(
                title: section.title,
                rows: section.rows.filter { row in
                    let keys = row.keys.joined(separator: " ")
                    return SearchWords.isIn("\(section.title) \(row.label) \(keys) \(row.context)", query)
                })
        }
        .filter { !$0.rows.isEmpty }
    }
}
