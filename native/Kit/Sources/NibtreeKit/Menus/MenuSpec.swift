/// The window a menu bar is for: the app's, or the one git opens as its merge tool.
public enum MenuMode: String, Hashable, Sendable {
    case app, mergeTool
}

/// Items that macOS does itself, by the names of the current app's menu.
public enum SystemItem: String, CaseIterable, Hashable, Sendable {
    case cut = "Cut"
    case copy = "Copy"
    case paste = "Paste"
    case services = "Services"
    case hide = "Hide"
    case hideOthers = "HideOthers"
    case showAll = "ShowAll"
    case quit = "Quit"
    case minimize = "Minimize"
    case zoom = "Maximize"
    case fullScreen = "Fullscreen"
    case closeWindow = "CloseWindow"
    case bringAllToFront = "BringAllToFront"
}

/// An item that runs a command of the app.
public struct MenuItemSpec: Hashable, Sendable {
    public let command: CommandId
    public let text: String
    /// Its usual keys, such as "CmdOrCtrl+Shift+P".
    public let keys: String?
    /// It has a check mark while what it names is on.
    public let isCheck: Bool

    init(_ command: CommandId, _ text: String, _ keys: String? = nil, isCheck: Bool = false) {
        self.command = command
        self.text = text
        self.keys = keys
        self.isCheck = isCheck
    }
}

public struct MenuSubmenu: Hashable, Sendable {
    public let text: String
    /// It shows only while one of these items does; empty for always.
    public let visibleWith: [CommandId]
    public let entries: [MenuEntry]
}

public indirect enum MenuEntry: Hashable, Sendable {
    case command(MenuItemSpec)
    case system(SystemItem, String? = nil)
    /// `visibleWith` as in a submenu.
    case separator(visibleWith: [CommandId])
    case nested(MenuSubmenu)
    /// The recent workspaces and folders, a line, and the item that forgets them.
    case recentThings(String, clear: MenuItemSpec)

    static let line = MenuEntry.separator(visibleWith: [])

    static func item(_ command: CommandId, _ text: String, _ keys: String? = nil) -> MenuEntry {
        .command(MenuItemSpec(command, text, keys))
    }

    static func check(_ command: CommandId, _ text: String, _ keys: String? = nil) -> MenuEntry {
        .command(MenuItemSpec(command, text, keys, isCheck: true))
    }

    static func submenu(_ text: String, visibleWith: [CommandId] = [], _ entries: [MenuEntry]) -> MenuEntry {
        .nested(MenuSubmenu(text: text, visibleWith: visibleWith, entries: entries))
    }

    static func recent(_ text: String, clear: MenuItemSpec) -> MenuEntry {
        .recentThings(text, clear: clear)
    }
}

public struct TopMenu: Hashable, Sendable {
    /// macOS puts its own things into these: the services, the open windows, a search field.
    public enum Role: String, Hashable, Sendable {
        case app, window, help
    }

    public let text: String
    public let role: Role?
    public let entries: [MenuEntry]

    init(_ text: String, role: Role? = nil, _ entries: [MenuEntry]) {
        self.text = text
        self.role = role
        self.entries = entries
    }
}

/// The menu bar as data: the macOS half of `src/lib/menu/menuSpec.ts`. `Fixtures/menu-cases.json` keeps both equal.
public enum MenuSpec {
    public static func menus(_ mode: MenuMode = .app, appName: String = AppInfo.name) -> [TopMenu] {
        switch mode {
        case .app:
            [app(mode, appName), file, edit(mode), view, code, git, window(mode), help(mode, appName)]
        case .mergeTool:
            [app(mode, appName), edit(mode), window(mode), help(mode, appName)]
        }
    }

    /// Every item that runs a command, those of submenus included, in menu order.
    public static func items(_ menus: [TopMenu]) -> [MenuItemSpec] {
        menus.flatMap { items($0.entries) }
    }

    static func items(_ entries: [MenuEntry]) -> [MenuItemSpec] {
        entries.flatMap { entry -> [MenuItemSpec] in
            switch entry {
            case .command(let item): [item]
            case .nested(let submenu): items(submenu.entries)
            case .recentThings(_, let clear): [clear]
            case .system, .separator: []
            }
        }
    }
}
