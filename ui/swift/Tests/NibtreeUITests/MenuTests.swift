import AppKit
import NibtreeTokens
import Testing

@testable import NibtreeUI

private func command(_ label: String, disabled: Bool = false, checked: Bool? = nil) -> NMenuItem {
    .command(NMenuCommand(label: label, disabled: disabled, checked: checked, action: {}))
}

/// menuModel.test.ts's items.
private let items: [NMenuItem] = [
    command("Open"),
    .separator,
    command("Rename", disabled: true),
    .submenu(NMenuSubmenu(label: "Copy", submenu: [command("Path"), command("Name")])),
    command("Delete"),
]

/// menuModel.ts's steps and Menu.svelte's keys.
@Suite("Menu keys")
struct MenuPathTests {
    private func isClose(_ effect: NMenuEffect) -> Bool {
        if case .close = effect { true } else { false }
    }

    private func step(_ effect: NMenuEffect) -> Int? {
        if case .step(let step) = effect { step } else { nil }
    }

    private func ran(_ effect: NMenuEffect) -> String? {
        if case .run(let command) = effect { command.label } else { nil }
    }

    /// The path after some keys that ask nothing of the owner.
    private func path(_ keys: [NMenuKey], keyboard: Bool = false) -> NMenuPath {
        var path = NMenuPath(items: items, keyboard: keyboard)
        for key in keys {
            _ = path.press(key, in: items, steps: false)
        }
        return path
    }

    @Test("Up and Down skip separators and disabled items, and wrap")
    func steps() {
        #expect(NMenuPath.step(items, from: nil, by: 1) == 0)
        #expect(NMenuPath.step(items, from: 0, by: 1) == 3)
        #expect(NMenuPath.step(items, from: 4, by: 1) == 0)
        #expect(NMenuPath.step(items, from: 0, by: -1) == 4)
        #expect(NMenuPath.step(items, from: nil, by: -1) == 4)
        #expect(NMenuPath.step([.separator], from: nil, by: 1) == nil)
        #expect(NMenuPath.step([], from: nil, by: 1) == nil)
    }

    @Test("a letter jumps to the next item that starts with it, past disabled ones")
    func letters() {
        #expect(NMenuPath.match(items, from: nil, letter: "o") == 0)
        #expect(NMenuPath.match(items, from: nil, letter: "C") == 3)
        #expect(NMenuPath.match(items, from: nil, letter: "r") == nil)
        #expect(NMenuPath.match(items, from: 4, letter: "d") == 4)
        #expect(NMenuPath.match(items, from: 0, letter: "z") == nil)
        #expect(NMenuPath.match([], from: nil, letter: "z") == nil)
        #expect(path([.down, .letter("z")]).lit == [0])
    }

    @Test("nothing is lit at first, or the first item when opened with the keyboard")
    func start() {
        #expect(path([]).lit == [nil])
        #expect(path([], keyboard: true).lit == [0])
        #expect(path([.end]).lit == [4])
        #expect(path([.end, .home]).lit == [0])
    }

    @Test("Right opens a submenu and Left or Escape closes only that")
    func submenu() {
        let open = path([.letter("c"), .right, .down])
        #expect(open.open == [3])
        #expect(open.lit == [3, 0])
        #expect(open.menus(from: items).map(\.count) == [5, 2])
        for key in [NMenuKey.left, .escape] {
            var closed = open
            let effect = closed.press(key, in: items, steps: false)
            #expect(!isClose(effect))
            #expect(closed.open.isEmpty)
            #expect(closed.lit == [3])
        }
        #expect(path([.letter("c"), .enter], keyboard: true).lit == [3, 0])
    }

    @Test("Left and Escape close the menu; in a bar Left and Right go to the next menu")
    func leaving() {
        var menu = path([.down])
        let left = menu.press(.left, in: items, steps: false)
        let escape = menu.press(.escape, in: items, steps: true)
        let right = menu.press(.right, in: items, steps: false)
        let barLeft = menu.press(.left, in: items, steps: true)
        let barRight = menu.press(.right, in: items, steps: true)
        #expect(isClose(left))
        #expect(isClose(escape))
        #expect(!isClose(right) && step(right) == nil)
        #expect(step(barLeft) == -1)
        #expect(step(barRight) == 1)
    }

    @Test("Enter and Space run the lit command, in a submenu too; with nothing lit they do nothing")
    func running() {
        var none = path([])
        var first = path([.down])
        var inner = path([.letter("c"), .right, .end])
        let nothing = none.press(.enter, in: items, steps: false)
        let open = first.press(.enter, in: items, steps: false)
        let name = inner.press(.space, in: items, steps: false)
        #expect(ran(nothing) == nil)
        #expect(ran(open) == "Open")
        #expect(ran(name) == "Name")
    }

    @Test("the pointer lights a row, opens its submenu and closes another row's; disabled rows change nothing")
    func pointing() {
        var menu = path([])
        menu.point(at: 3, depth: 0, in: items)
        menu.point(at: 1, depth: 1, in: items)
        #expect(menu.lit == [3, 1])
        menu.point(at: 3, depth: 0, in: items)
        menu.point(at: 2, depth: 0, in: items)
        menu.point(at: 1, depth: 0, in: items)
        #expect(menu.lit == [3, 1])
        menu.point(at: 4, depth: 0, in: items)
        #expect(menu.lit == [4])
        #expect(menu.open.isEmpty)
        let disabled = menu.run(2, depth: 0, in: items)
        #expect(ran(disabled) == nil)
    }

    @Test("a submenu whose row is gone from the items is closed")
    func goneItems() {
        let open = path([.letter("c"), .right])
        #expect(open.menus(from: [command("Open")]).count == 1)
    }
}

/// menuModel.ts's `placeMenu` and Menu.svelte's sizes.
@Suite("Menu places")
@MainActor
struct MenuPlaceTests {
    private let room = CGSize(width: 800, height: 600)

    private func corner(_ x: CGFloat, _ y: CGFloat, _ size: CGSize, alignEnd: Bool = false) -> CGPoint {
        NMenuPlace.corner(of: size, at: CGPoint(x: x, y: y), alignEnd: alignEnd, room: room)
    }

    @Test("it opens at the point, or its right edge there, and stays inside the room")
    func corners() {
        let size = CGSize(width: 200, height: 150)
        #expect(corner(100, 100, size) == CGPoint(x: 100, y: 100))
        #expect(corner(750, 550, size) == CGPoint(x: 596, y: 446))
        #expect(corner(300, 10, size, alignEnd: true) == CGPoint(x: 100, y: 10))
        #expect(corner(100, 10, size, alignEnd: true) == CGPoint(x: 4, y: 10))
        #expect(corner(10, 10, CGSize(width: 200, height: 700)) == CGPoint(x: 10, y: 4))
    }

    @Test("a submenu opens beside its row, and a menu too tall for the room is cut to it")
    func boxes() {
        let looks = [NMenuLook(items: items), NMenuLook(items: [command("Path")])]
        let boxes = NMenuPlace.boxes(
            looks, open: [3], at: CGPoint(x: 100, y: 50), alignEnd: false, scrolled: [0, 0], room: room)
        #expect(boxes[0].origin == CGPoint(x: 100, y: 50))
        #expect(boxes[1].minX == boxes[0].maxX - 3)
        #expect(boxes[1].minY == 50 + 1 + looks[0].rows[3].top - 4)
        let tall = NMenuLook(items: Array(repeating: command("Open"), count: 60))
        let cut = NMenuPlace.boxes(
            [tall], open: [], at: CGPoint(x: 0, y: 50), alignEnd: false, scrolled: [0], room: room)
        #expect(cut[0] == CGRect(x: 4, y: 4, width: 200, height: 592))
    }

    @Test("rows, separators and the check's room are the tokens' sizes")
    func sizes() {
        let line = NTextMetrics.lineBox(NTypography.FontKey(GMTextStyles.body), lineHeight: nil).height
        let look = NMenuLook(items: items)
        #expect(look.rows.map(\.top) == [4, line + 18, line + 23, 2 * line + 33, 3 * line + 43])
        #expect(look.size == CGSize(width: 200, height: 4 * line + 59))
        #expect(NMenuLook(items: []).size == CGSize(width: 200, height: 10))
        // The margins of two separators in a row are one.
        #expect(NMenuLook(items: [.separator, .separator]).rows.map(\.top) == [8, 13])
        #expect(!look.checks)
        #expect(NMenuLook(items: [command("Wrap", checked: false)]).checks)
    }

    @Test("a point finds its item, not a separator or the padding")
    func rows() {
        let look = NMenuLook(items: items)
        #expect(look.row(at: CGPoint(x: 20, y: 5), width: 198) == 0)
        #expect(look.row(at: CGPoint(x: 20, y: look.rows[1].top), width: 198) == nil)
        #expect(look.row(at: CGPoint(x: 1, y: 5), width: 198) == nil)
        #expect(look.row(at: CGPoint(x: 20, y: 1), width: 198) == nil)
    }
}

extension Windowed {
    /// What an open menu hears. The window is the test's own and never on screen.
    @Suite("Menu events")
    @MainActor
    struct MenuWatchTests {
        @MainActor
        private final class Heard {
            var keys: [NMenuKey] = []
            var left = 0
        }

        private func makeWindow() -> NSWindow {
            let window = NSWindow(
                contentRect: CGRect(x: 0, y: 0, width: 300, height: 200), styleMask: [.titled], backing: .buffered,
                defer: false)
            window.isReleasedWhenClosed = false
            return window
        }

        /// A watch over one menu at the top left, 100 points wide and 60 high.
        private func makeWatch(in window: NSWindow) -> (watch: NMenuWatch, heard: Heard) {
            let (watch, heard) = (NMenuWatch(), Heard())
            watch.start(in: window, onKey: { heard.keys.append($0) }, onLeave: { heard.left += 1 })
            watch.panels[[]] = CGRect(x: 0, y: 0, width: 100, height: 60)
            return (watch, heard)
        }

        private func press(
            _ type: NSEvent.EventType, _ x: CGFloat, _ y: CGFloat, in window: NSWindow
        ) throws -> NSEvent {
            try #require(
                NSEvent.mouseEvent(
                    with: type, location: CGPoint(x: x, y: 200 - y), modifierFlags: [], timestamp: 0,
                    windowNumber: window.windowNumber, context: nil, eventNumber: 0, clickCount: 1, pressure: 1))
        }

        private func key(
            _ code: UInt16, _ characters: String, _ flags: NSEvent.ModifierFlags = [], in window: NSWindow
        ) throws -> NSEvent {
            try #require(
                NSEvent.keyEvent(
                    with: .keyDown, location: .zero, modifierFlags: flags, timestamp: 0,
                    windowNumber: window.windowNumber, context: nil, characters: characters,
                    charactersIgnoringModifiers: characters, isARepeat: false, keyCode: code))
        }

        @Test("the menu's keys stop there, other typing too; the app's shortcuts go on")
        func keys() throws {
            let window = makeWindow()
            let (watch, heard) = makeWatch(in: window)
            defer { watch.stop() }
            let down = try key(125, "\u{F701}", in: window)
            let letter = try key(1, "s", in: window)
            let tab = try key(48, "\t", in: window)
            let save = try key(1, "s", .command, in: window)
            #expect(!watch.passes(down))
            #expect(!watch.passes(letter))
            #expect(!watch.passes(tab))
            #expect(watch.passes(save))
            #expect(heard.keys == [.down, .letter("s")])
        }

        @Test("a press outside closes the menu and goes on; a right click on the menu stops there")
        func presses() throws {
            let window = makeWindow()
            let (watch, heard) = makeWatch(in: window)
            defer { watch.stop() }
            let inside = try press(.leftMouseDown, 10, 10, in: window)
            let menuClick = try press(.rightMouseDown, 10, 10, in: window)
            let outside = try press(.leftMouseDown, 200, 150, in: window)
            #expect(watch.passes(inside))
            #expect(!watch.passes(menuClick))
            #expect(heard.left == 0)
            #expect(watch.passes(outside))
            #expect(heard.left == 1)
        }

        @Test("another window coming to the front closes it, until it stopped")
        func windowLeft() {
            let window = makeWindow()
            let (watch, heard) = makeWatch(in: window)
            NotificationCenter.default.post(name: NSWindow.didResignKeyNotification, object: window)
            #expect(heard.left == 1)
            watch.stop()
            #expect(!watch.isRunning)
            NotificationCenter.default.post(name: NSWindow.didResignKeyNotification, object: window)
            #expect(heard.left == 1)
        }
    }
}
