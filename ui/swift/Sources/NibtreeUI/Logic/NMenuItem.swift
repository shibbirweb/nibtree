/// A command of an `NMenu`: the Swift side of ui/web `logic/menuModel.ts` `MenuCommand`.
public struct NMenuCommand: Sendable {
    public let label: String
    public let disabled: Bool
    public let danger: Bool
    /// Dim text on the right, such as a shortcut.
    public let hint: String?
    /// A check item: true shows a check mark, false leaves its place empty.
    public let checked: Bool?
    public let action: @MainActor @Sendable () -> Void

    public init(
        label: String, disabled: Bool = false, danger: Bool = false, hint: String? = nil, checked: Bool? = nil,
        action: @escaping @MainActor @Sendable () -> Void
    ) {
        self.label = label
        self.disabled = disabled
        self.danger = danger
        self.hint = hint
        self.checked = checked
        self.action = action
    }
}

/// An item that opens more items beside it: menuModel.ts's `MenuSubmenu`.
public struct NMenuSubmenu: Sendable {
    public let label: String
    public let submenu: [NMenuItem]
    public let disabled: Bool

    public init(label: String, submenu: [NMenuItem], disabled: Bool = false) {
        self.label = label
        self.submenu = submenu
        self.disabled = disabled
    }
}

/// One entry of an `NMenu`: menuModel.ts's `MenuItem`.
public enum NMenuItem: Sendable {
    case command(NMenuCommand)
    case submenu(NMenuSubmenu)
    case separator

    var label: String? {
        switch self {
        case .command(let command): command.label
        case .submenu(let submenu): submenu.label
        case .separator: nil
        }
    }

    var canHighlight: Bool {
        switch self {
        case .command(let command): !command.disabled
        case .submenu(let submenu): !submenu.disabled
        case .separator: false
        }
    }

    /// The items it opens, if it is a submenu.
    var submenu: [NMenuItem]? {
        if case .submenu(let submenu) = self {
            return submenu.submenu
        }
        return nil
    }

    /// Whether it is a check item, checked or not.
    var isCheck: Bool {
        if case .command(let command) = self {
            return command.checked != nil
        }
        return false
    }
}
