import NibtreeTokens
import SwiftUI

/// A context or drop-down menu at a point, with hints, separators and submenus: the Swift side of ui/web `Menu`
/// (docs/components/Menu.md). Arrow keys move, a letter jumps to the item that starts with it, Enter or Space runs,
/// Right opens a submenu, Left and Escape close.
///
/// Put it in an overlay of the window's content while it is open. It fills that room, draws only the menu, and lets
/// everything else through; `x` and `y` count from the room's top left, and the menu stays inside the room. A button
/// that opens one, such as `NSplitButton`, sends it up to the view with `.nibtreePopovers()` instead (`NMenuMark`).
///
/// The keys work it without the keyboard's focus, as in a system menu: the view that had the keyboard keeps it, so
/// `restoreFocus` in `onclose` matters only to an owner that moved the focus itself. `chosen`: a command ran.
/// `onstep` gets Left (-1) and Right (1) instead of closing, for a menu of a bar.
public struct NMenu: View {
    private let items: [NMenuItem]
    private let x: CGFloat
    private let y: CGFloat
    private let alignEnd: Bool
    private let label: String
    private let onclose: (Bool, Bool) -> Void
    private let onstep: ((Int) -> Void)?
    @State private var path: NMenuPath
    /// How far each menu that scrolls is scrolled up, by its `NMenuShown.id`.
    @State private var scrolled: [[Int]: CGFloat] = [:]
    @State private var watch = NMenuWatch()
    @Environment(\.displayScale) private var displayScale

    public init(
        items: [NMenuItem], x: CGFloat, y: CGFloat, alignEnd: Bool = false, keyboard: Bool = false,
        label: String = "Menu", onclose: @escaping (_ restoreFocus: Bool, _ chosen: Bool) -> Void,
        onstep: ((_ step: Int) -> Void)? = nil
    ) {
        self.items = items
        self.x = x
        self.y = y
        self.alignEnd = alignEnd
        self.label = label
        self.onclose = onclose
        self.onstep = onstep
        _path = State(initialValue: NMenuPath(items: items, keyboard: keyboard))
    }

    /// The menu listening through its button's watch, which knows where the button is (`NMenuMark`).
    func watched(by watch: NMenuWatch) -> NMenu {
        var menu = self
        menu._watch = State(initialValue: watch)
        return menu
    }

    public var body: some View {
        if watch.isRunning {
            // The items and callbacks of this update, not of the one the menu opened with.
            watch.onKey = { press($0) }
            watch.onLeave = { onclose(false, false) }
        }
        let scale = max(1, displayScale)
        return GeometryReader { room in
            ZStack(alignment: .topLeading) {
                ForEach(shown(in: room.size)) { menu in
                    NMenuPanel(
                        menu: menu, scale: scale, onPoint: { point(at: $0, in: menu.id) },
                        onPick: { pick($0, in: menu.id) }, onScroll: { scrolled[menu.id] = $0 },
                        onPlace: { watch.panels[menu.id] = $0 }
                    )
                    .onDisappear { watch.panels[menu.id] = nil }
                }
            }
        }
        .background {
            NLiveOnly {
                NMenuWindow { window in
                    watch.start(in: window, onKey: { press($0) }, onLeave: { onclose(false, false) })
                    watch.takeKeyboard()
                }
                .accessibilityHidden(true)
            }
        }
        .onDisappear { watch.stop() }
    }

    /// The menu and its open submenus, each at its place.
    private func shown(in room: CGSize) -> [NMenuShown] {
        let menus = path.menus(from: items)
        let looks = menus.map { NMenuLook(items: $0) }
        let ids = menus.indices.map { Array(path.open.prefix($0)) }
        let boxes = NMenuPlace.boxes(
            looks, open: path.open, at: CGPoint(x: x, y: y), alignEnd: alignEnd,
            scrolled: ids.map { scrolled[$0] ?? 0 }, room: room)
        return menus.indices.map { depth in
            let name = depth == 0 ? label : menus[depth - 1][path.open[depth - 1]].label
            return NMenuShown(
                id: ids[depth], label: name ?? label, look: looks[depth], lit: path.lit[depth], box: boxes[depth])
        }
    }

    private func show(_ next: NMenuPath) {
        if next != path {
            path = next
        }
    }

    /// A menu's depth is how many rows were opened on the way to it.
    private func point(at row: Int, in menu: [Int]) {
        var next = path
        next.point(at: row, depth: menu.count, in: items)
        show(next)
    }

    private func pick(_ row: Int, in menu: [Int]) {
        var next = path
        let effect = next.run(row, depth: menu.count, in: items)
        show(next)
        perform(effect)
    }

    private func press(_ key: NMenuKey) {
        var next = path
        let effect = next.press(key, in: items, steps: onstep != nil)
        show(next)
        perform(effect)
    }

    private func perform(_ effect: NMenuEffect) {
        switch effect {
        case .stay: break
        case .close: onclose(true, false)
        case .step(let step): onstep?(step)
        case .run(let command):
            onclose(true, true)
            command.action()
        }
    }
}
