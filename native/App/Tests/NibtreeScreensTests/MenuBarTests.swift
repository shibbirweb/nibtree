import AppKit
import NibtreeKit
import Testing

@testable import NibtreeScreens

/// The real `NSMenu` beside the kit's data. Its keys are tried by asking the menu; no event is sent to the system.
@MainActor
@Suite("Menu bar", .serialized, .timeLimit(.minutes(1)))
struct MenuBarTests {
    @MainActor
    final class Front {
        var window: MainWindow?
        var ran: [CommandId] = []
    }

    private let us = KeyboardLayout([:])

    private func makeWindow(_ answers: [String: String] = [:]) throws -> MainWindow {
        let client = CoreClient(transport: AnsweringCore(answers))
        try client.start()
        return MainWindow(named: "Menu", client: client, windowLabel: "menu \(UUID().uuidString)")
    }

    private func makeBar(_ front: Front, layout: KeyboardLayout? = nil) -> MenuBar {
        MenuBar(
            window: { front.window }, appCommands: [.fileNewWindow: { front.ran.append(.fileNewWindow) }],
            layout: layout ?? us)
    }

    /// Every item of a menu and its submenus, in order.
    private func all(_ menu: NSMenu) -> [NSMenuItem] {
        menu.items.flatMap { item in [item] + (item.submenu.map { all($0) } ?? []) }
    }

    private func item(_ command: CommandId, in bar: MenuBar) throws -> NSMenuItem {
        try #require(all(bar.menu).first { MenuBar.command(of: $0) == command })
    }

    /// As when a person opens the menu that has the item.
    private func opened(_ command: CommandId, in bar: MenuBar) throws -> NSMenuItem {
        let item = try self.item(command, in: bar)
        bar.menuNeedsUpdate(try #require(item.menu))
        return item
    }

    private func isOn(_ command: CommandId, in bar: MenuBar) throws -> Bool {
        bar.validateMenuItem(try opened(command, in: bar))
    }

    private func press(
        _ code: UInt16, _ typed: String, _ held: NSEvent.ModifierFlags, in bar: MenuBar
    ) throws -> Bool {
        let event = try #require(
            NSEvent.keyEvent(
                with: .keyDown, location: .zero, modifierFlags: held, timestamp: 0, windowNumber: 0, context: nil,
                characters: typed, charactersIgnoringModifiers: typed, isARepeat: false, keyCode: code))
        return bar.menu.performKeyEquivalent(with: event)
    }

    @Test("has the items of the data, in order, each with something behind it")
    func items() throws {
        let bar = makeBar(Front())
        #expect(bar.menu.items.map(\.title) == MenuSpec.menus().map(\.text))
        for (top, spec) in zip(bar.menu.items, MenuSpec.menus()) {
            compare(try #require(top.submenu), spec.entries)
        }
    }

    private func compare(_ menu: NSMenu, _ entries: [MenuEntry]) {
        #expect(menu.items.count == entries.count, "\(menu.title)")
        for (item, entry) in zip(menu.items, entries) {
            switch entry {
            case .command(let spec):
                #expect(item.title == spec.text)
                #expect(item.identifier?.rawValue == spec.command.rawValue)
                #expect(item.action != nil && item.target is MenuBar)
                let binding = spec.keys.flatMap { Keybinding(keys: $0) }
                let character = binding.map { MenuKey($0, on: us).character } ?? ""
                let held = binding?.modifiers ?? []
                #expect(item.keyEquivalent == character, "\(spec.text)")
                #expect(item.keyEquivalentModifierMask == held, "\(spec.text)")
            case .system(let system, let text):
                #expect(text == nil || item.title == text)
                // Services has a menu of its own; the others are found by whoever has the keyboard.
                #expect((item.action == nil || item.submenu != nil) == (system == .services))
                #expect(item.target == nil || system == .services)
            case .separator:
                #expect(item.isSeparatorItem)
            case .nested(let submenu):
                #expect(item.title == submenu.text)
                if let menu = item.submenu {
                    compare(menu, submenu.entries)
                }
            case .recentThings(let text, _):
                #expect(item.title == text)
                #expect(item.submenu?.items.count == 2)
            }
        }
    }

    @Test("every command works, waits for its part or is left out")
    func commands() throws {
        let window = try makeWindow()
        defer { window.close() }
        for command in CommandId.allCases {
            let places = [
                window.commands.has(command), CommandId.waiting[command] != nil, CommandId.leftOut.contains(command),
            ]
            #expect(places.filter { $0 }.count == 1, "\(command.rawValue)")
        }
    }

    @Test("folder items need something open, and a waiting item stays grey")
    func folderItems() async throws {
        let front = Front()
        let bar = makeBar(front)
        let window = try makeWindow(["open_workspace": #"{"root":"/x/é","name":"é","repos":[]}"#])
        defer { window.close() }
        front.window = window
        let commands = [CommandId.fileAddFolder, .fileSaveWorkspace, .fileCloseFolder]
        for command in commands {
            #expect(try !isOn(command, in: bar), "\(command)")
        }
        #expect(try isOn(.fileOpenFolder, in: bar))
        await window.store.open(folderPath: "/x/é")
        for command in commands {
            #expect(try isOn(command, in: bar), "\(command)")
        }
        #expect(try isOn(.fileNewFile, in: bar))
        #expect(try isOn(.editGoToFile, in: bar))
        #expect(try isOn(.editFindInFiles, in: bar))
        #expect(try isOn(.editNavigationBar, in: bar))
        #expect(try !isOn(.gitShowLocalChanges, in: bar))
        #expect(try opened(.viewClearCache, in: bar).isHidden)
        #expect(try opened(.gitContinueOp, in: bar).isHidden)
        window.commands.run(.fileCloseFolder)
        #expect(window.store.folders.isEmpty)
        #expect(window.title == AppInfo.name)
    }

    @Test("follows the window in front: a check mark, and what is open")
    func twoWindows() throws {
        let front = Front()
        let bar = makeBar(front)
        let (one, two) = (try makeWindow(), try makeWindow())
        defer {
            one.close()
            two.close()
        }
        front.window = one
        one.commands.run(.viewThemeDark)
        #expect(try opened(.viewThemeDark, in: bar).state == .on)
        #expect(try opened(.viewThemeSystem, in: bar).state == .off)
        front.window = two
        #expect(try opened(.viewThemeDark, in: bar).state == .off)
        #expect(try opened(.viewThemeSystem, in: bar).state == .on)
        // Without a window only what needs none.
        front.window = nil
        #expect(try isOn(.fileNewWindow, in: bar))
        #expect(try !isOn(.fileOpenWorkspace, in: bar))
        #expect(try !isOn(.viewThemeDark, in: bar))
    }

    @Test("lists the recent things over Clear Recent, once")
    func recent() throws {
        let front = Front()
        let bar = makeBar(front)
        let window = try makeWindow()
        defer { window.close() }
        front.window = window
        #expect(try !isOn(.fileClearRecent, in: bar))
        window.settings.update { $0.recentFolders = ["/srv/é", "/Users/me/b"] }
        let clear = try opened(.fileClearRecent, in: bar)
        #expect(clear.menu?.items.map(\.title) == ["/srv/é", "~/b", "", "Clear Recent"])
        _ = try opened(.fileClearRecent, in: bar)
        #expect(clear.menu?.items.count == 4)
        #expect(bar.validateMenuItem(clear))
        window.commands.run(.fileClearRecent)
        #expect(try opened(.fileClearRecent, in: bar).menu?.items.count == 2)
    }

    @Test("the zoom items change the size of the code by one, and stop at the largest")
    func zoom() throws {
        let window = try makeWindow()
        defer { window.close() }
        let size = { window.settings.preferences[Preferences.editorFontSize] }
        window.commands.run(.viewZoomIn)
        #expect(size() == 14)
        for _ in 0..<20 {
            window.commands.run(.viewZoomIn)
        }
        #expect(size() == 20)
        window.commands.run(.viewZoomReset)
        #expect(size() == 13)
        window.commands.run(.viewZoomOut)
        #expect(size() == 12)
    }

    @Test("a custom key runs its command and shows in the menu, a removed one is gone")
    func customKeys() throws {
        let front = Front()
        let bar = makeBar(front)
        let window = try makeWindow()
        defer { window.close() }
        front.window = window
        window.settings.set(
            Preferences.keybindings, to: [.viewThemeDark: "CmdOrCtrl+Shift+Y", .viewZoomIn: .removed])
        #expect(try press(16, "y", [.command, .shift], in: bar))
        #expect(window.settings.preferences[Preferences.theme] == .dark)
        let dark = try opened(.viewThemeDark, in: bar)
        #expect(dark.keyEquivalent == "y")
        #expect(dark.keyEquivalentModifierMask == [.command, .shift])
        #expect(try opened(.viewZoomIn, in: bar).keyEquivalent.isEmpty)
        #expect(try !press(24, "=", .command, in: bar))
        #expect(window.settings.preferences[Preferences.editorFontSize] == 13)
    }

    @Test("a German keyboard's menu shows what its keys type")
    func germanKeys() throws {
        let bar = makeBar(Front(), layout: KeyboardLayout(["BracketRight": "+", "Minus": "ß"]))
        #expect(try item(.windowNextTab, in: bar).keyEquivalent == "+")
        #expect(try item(.viewZoomOut, in: bar).keyEquivalent == "ß")
        #expect(try item(.editUndo, in: bar).keyEquivalent == "z")
    }

    @Test("a dialog keeps the keys and items from doing anything but typing")
    func dialogs() throws {
        let front = Front()
        let bar = makeBar(front)
        let window = try makeWindow()
        defer { window.close() }
        front.window = window
        window.commands.run(.helpShortcuts)
        #expect(window.isShortcutsOpen)
        #expect(try !press(24, "=", .command, in: bar))
        #expect(window.settings.preferences[Preferences.editorFontSize] == 13)
        #expect(try !isOn(.viewZoomIn, in: bar))
        #expect(try isOn(.editSelectAll, in: bar))
        window.isShortcutsOpen = false
        #expect(try press(24, "=", .command, in: bar))
        #expect(window.settings.preferences[Preferences.editorFontSize] == 14)
    }

    /// A view that keeps Cmd+K, as the terminal will.
    private final class KeyView: NSView, KeyOwning {
        override var acceptsFirstResponder: Bool { true }
        func ownsKey(_ press: PressedKey) -> Bool {
            press.binding == Keybinding(code: "KeyK", command: true)
        }
    }

    @Test("who has the keyboard: a view that owns the key, a text field, nobody")
    func owners() throws {
        let window = try makeWindow()
        defer { window.close() }
        let clear = PressedKey(typed: "k", Keybinding(code: "KeyK", command: true))
        let save = PressedKey(typed: "s", Keybinding(code: "KeyS", command: true))
        #expect(KeyboardOwner(of: clear, in: window) == .nobody)
        #expect(KeyboardOwner(of: clear, in: nil) == .nobody)
        let content = try #require(window.contentView)
        let view = KeyView(frame: .zero)
        let inside = NSTextView(frame: .zero)
        view.addSubview(inside)
        content.addSubview(view)
        #expect(window.makeFirstResponder(view))
        #expect(KeyboardOwner(of: clear, in: window) == .view)
        #expect(KeyboardOwner(of: save, in: window) == .nobody)
        #expect(window.makeFirstResponder(inside))
        #expect(KeyboardOwner(of: clear, in: window) == .view)
        #expect(KeyboardOwner(of: save, in: window) == .textField)
        inside.isEditable = false
        #expect(KeyboardOwner(of: save, in: window) == .nobody)
    }

    @Test("reads the layout of this machine")
    func layout() {
        let layout = KeyboardLayout.current
        #expect(MenuKey(Keybinding(code: "Digit1", command: true), on: layout).character.count == 1)
        #expect(layout == KeyboardLayout.current)
    }
}
