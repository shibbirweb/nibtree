import AppKit
import NibtreeKit

/// The app's menu bar: built once from `MenuSpec`, one for all windows. It asks the window in front how its items are
/// when a menu opens or a key is pressed, so there is no copy of the state to keep in step.
@MainActor
public final class MenuBar: NSObject, NSMenuDelegate, NSMenuItemValidation {
    /// What the window in front says at one moment.
    private struct Moment {
        let window: MainWindow?
        let state: MenuState
        let custom: CustomKeys
        let isDialogOpen: Bool
    }

    let menu = KeyedMenu(title: "")
    private let specs = MenuSpec.menus()
    /// The items by their command, with what the menu says of them.
    private var items: [CommandId: (item: NSMenuItem, spec: MenuItemSpec)] = [:]
    /// Lines and submenus that show only while one of these items does.
    private var dependents: [(item: NSMenuItem, commands: [CommandId])] = []
    private weak var recentMenu: NSMenu?
    private weak var servicesMenu: NSMenu?
    private var roles: [TopMenu.Role: NSMenu] = [:]

    private let window: () -> MainWindow?
    private let appCommands: [CommandId: @MainActor () -> Void]
    private var layout: KeyboardLayout
    /// The custom keys and the layout that the items show.
    private var shownKeys: (custom: CustomKeys, layout: KeyboardLayout)?

    /// `window` is the one in front, if any; `appCommands` are what works without one.
    public convenience init(
        window: @escaping () -> MainWindow?, appCommands: [CommandId: @MainActor () -> Void]
    ) {
        self.init(window: window, appCommands: appCommands, layout: KeyboardLayout.current)
    }

    init(
        window: @escaping () -> MainWindow?, appCommands: [CommandId: @MainActor () -> Void], layout: KeyboardLayout
    ) {
        self.window = window
        self.appCommands = appCommands
        self.layout = layout
        super.init()
        for spec in specs {
            let item = NSMenuItem(title: spec.text, action: nil, keyEquivalent: "")
            let submenu = makeMenu(spec.text, spec.entries)
            item.submenu = submenu
            if let role = spec.role {
                roles[role] = submenu
            }
            menu.addItem(item)
        }
        showKeys([:])
        menu.onKey = { [weak self] event in self?.handle(event) }
        NotificationCenter.default.addObserver(
            self, selector: #selector(layoutChanged(_:)),
            name: NSTextInputContext.keyboardSelectionDidChangeNotification, object: nil)
    }

    /// Makes it the app's. macOS fills the services, lists the windows and puts its search field into Help.
    public func install(in application: NSApplication) {
        application.mainMenu = menu
        application.servicesMenu = servicesMenu
        application.windowsMenu = roles[.window]
        application.helpMenu = roles[.help]
    }

    // MARK: Building

    private func makeMenu(_ title: String, _ entries: [MenuEntry]) -> NSMenu {
        let menu = NSMenu(title: title)
        menu.delegate = self
        for entry in entries {
            menu.addItem(makeItem(entry))
        }
        return menu
    }

    private func makeItem(_ entry: MenuEntry) -> NSMenuItem {
        switch entry {
        case .command(let spec):
            return makeCommandItem(spec)
        case .system(let system, let text):
            let item = system.makeItem(text)
            if system == .services {
                let services = NSMenu(title: item.title)
                item.submenu = services
                servicesMenu = services
            }
            return item
        case .separator(let visibleWith):
            let item = NSMenuItem.separator()
            dependents.append((item: item, commands: visibleWith))
            return item
        case .nested(let submenu):
            let item = NSMenuItem(title: submenu.text, action: nil, keyEquivalent: "")
            item.submenu = makeMenu(submenu.text, submenu.entries)
            dependents.append((item: item, commands: submenu.visibleWith))
            return item
        case .recentThings(let text, let clear):
            let item = NSMenuItem(title: text, action: nil, keyEquivalent: "")
            let recent = makeMenu(text, [.separator(visibleWith: []), .command(clear)])
            item.submenu = recent
            recentMenu = recent
            return item
        }
    }

    private func makeCommandItem(_ spec: MenuItemSpec) -> NSMenuItem {
        let item = NSMenuItem(title: spec.text, action: #selector(runItem(_:)), keyEquivalent: "")
        item.target = self
        item.identifier = NSUserInterfaceItemIdentifier(spec.command.rawValue)
        // The keys are worked out for the layout here.
        item.allowsAutomaticKeyEquivalentLocalization = false
        items[spec.command] = (item: item, spec: spec)
        return item
    }

    // MARK: The window in front

    private func now() -> Moment {
        let front = window()
        let custom = front.map { $0.settings.preferences[Preferences.keybindings] } ?? [:]
        return Moment(
            window: front, state: MenuState(front?.menuInputs ?? MenuInputs()),
            custom: ShortcutSettings.usable(custom),
            isDialogOpen: (front?.isDialogOpen ?? false) || NSApplication.shared.modalWindow != nil)
    }

    private func isEnabled(_ command: CommandId, at moment: Moment) -> Bool {
        let works = moment.window.map { $0.commands.has(command) } ?? (appCommands[command] != nil)
        return works && moment.state.isEnabled(command) && (!moment.isDialogOpen || command.worksInDialogs)
    }

    public func menuNeedsUpdate(_ menu: NSMenu) {
        let moment = now()
        showKeys(moment.custom)
        for (command, entry) in items {
            let state = moment.state[command]
            entry.item.title = state?.text ?? entry.spec.text
            entry.item.state = state?.isChecked == true ? .on : .off
            entry.item.isHidden = !moment.state.isVisible(command) || CommandId.leftOut.contains(command)
        }
        for entry in dependents {
            entry.item.isHidden = !moment.state.isShown(with: entry.commands)
        }
        if menu === recentMenu {
            listRecent(in: menu, for: moment.window)
        }
    }

    public func validateMenuItem(_ menuItem: NSMenuItem) -> Bool {
        let moment = now()
        if menuItem.representedObject is RecentEntry {
            return !moment.isDialogOpen
        }
        return Self.command(of: menuItem).map { isEnabled($0, at: moment) } ?? true
    }

    static func command(of item: NSMenuItem) -> CommandId? {
        item.identifier.flatMap { CommandId(rawValue: $0.rawValue) }
    }

    // MARK: Running

    @objc private func runItem(_ sender: NSMenuItem) {
        if let command = Self.command(of: sender) {
            run(command, in: window())
        }
    }

    private func run(_ command: CommandId, in window: MainWindow?) {
        if let window {
            window.commands.run(command)
        } else {
            appCommands[command]?()
        }
    }

    /// Puts what was open before over the line and Clear Recent, which stay.
    private func listRecent(in menu: NSMenu, for window: MainWindow?) {
        for item in menu.items where item.representedObject is RecentEntry {
            menu.removeItem(item)
        }
        guard let window else {
            return
        }
        let entries = RecentEntry.all(window.settings.state, besides: window.store.workspace)
        for (index, entry) in entries.enumerated() {
            let item = NSMenuItem(title: entry.menuText, action: #selector(openRecent(_:)), keyEquivalent: "")
            item.target = self
            item.representedObject = entry
            menu.insertItem(item, at: index)
        }
    }

    @objc private func openRecent(_ sender: NSMenuItem) {
        if let entry = sender.representedObject as? RecentEntry {
            window()?.open(recent: entry.content)
        }
    }

    // MARK: Keys

    /// Shows the keys of the items, only when they are others than before.
    private func showKeys(_ custom: CustomKeys) {
        if let shownKeys, shownKeys.custom == custom, shownKeys.layout == layout {
            return
        }
        shownKeys = (custom: custom, layout: layout)
        for (command, entry) in items {
            // A key that the menu leaves out on purpose (Changes) stays out unless someone gave it another.
            let keys = custom[command].map(\.keys) ?? entry.spec.keys
            let key = keys.flatMap { Keybinding(keys: $0) }.map { MenuKey($0, on: layout) }
            entry.item.keyEquivalent = key?.character ?? ""
            entry.item.keyEquivalentModifierMask = key?.binding.modifiers ?? []
        }
    }

    @objc private func layoutChanged(_ notification: Notification) {
        layout = KeyboardLayout.current
    }

    /// Whether a key was used here; nil lets AppKit look for it in the menus, for what is macOS's own.
    private func handle(_ event: NSEvent) -> Bool? {
        guard event.type == .keyDown else {
            return nil
        }
        let moment = now()
        let press = PressedKey(event)
        let owner = KeyboardOwner(of: press, in: NSApplication.shared.keyWindow ?? moment.window)
        let route = KeyRouter(moment.custom).route(press, owner: owner, isDialogOpen: moment.isDialogOpen) { command in
            isEnabled(command, at: moment) || moment.window?.commands.standIn(for: command) != nil
        }
        switch route {
        case .run(let command):
            run(moment.window?.commands.standIn(for: command) ?? command, in: moment.window)
            return true
        case .view:
            return false
        case .system:
            // A key taken away from an item must not be found there.
            showKeys(moment.custom)
            return nil
        }
    }
}
