import NibtreeTokens
import SwiftUI

/// One menu of an `NMenuBar`: its name and its items. `strong` sets the app's own menu name in bold.
public struct NMenuBarMenu: Sendable {
    public let label: String
    public let items: [NMenuItem]
    public let strong: Bool

    public init(label: String, items: [NMenuItem], strong: Bool = false) {
        self.label = label
        self.items = items
        self.strong = strong
    }
}

/// `panel` is a background with a line under it, `none` neither, for a bar inside an app header.
public enum NMenuBarSurface: String, CaseIterable, Sendable {
    case panel, none
}

/// A bar of menus under their names, like a window's File, Edit and View: the Swift side of ui/web `MenuBar`
/// (docs/components/MenuBar.md). A click on a name opens its menu; while one is open, pointing at another name opens
/// that one, and Left and Right move along the bar. With the keyboard's focus, the arrows, Home and End move between
/// the names, and Down, Return or Space opens one.
///
/// A click does not take the keyboard's focus, so Copy or Paste act on the view that has it. The open menu shows over
/// the view with `.nibtreePopovers()`, which every window's content has once; without it the bar opens nothing.
public struct NMenuBar: View {
    /// The open menu. Each has a watch of its own, so the one that closes cannot stop the next one's.
    private struct Open {
        let index: Int
        let keyboard: Bool
        let watch: NMenuWatch
    }

    private let menus: [NMenuBarMenu]
    private let label: String
    private let look: NMenuBarLook
    /// What it keeps, in one state: SwiftUI pays for each one.
    private struct Kept {
        var open: Open?
        var hovered: Int?
        /// The name the keyboard is on.
        var current: Int = 0
    }

    @State private var kept = Kept()
    private var open: Open? { get { kept.open } nonmutating set { kept.open = newValue } }
    private var hovered: Int? { get { kept.hovered } nonmutating set { kept.hovered = newValue } }
    private var current: Int { get { kept.current } nonmutating set { kept.current = newValue } }

    public init(menus: [NMenuBarMenu], label: String = "Menu bar", surface: NMenuBarSurface = .panel) {
        self.menus = menus
        self.label = label
        look = NMenuBarLook(menus: menus, surface: surface)
    }

    public var body: some View {
        let (look, hot, focus, opened) = (look, hovered, current, shown?.index)
        NMenuBarFrame(look: look, opened: opened.map { look.frames[$0] }) {
            Canvas(opaque: false, rendersAsynchronously: false) { context, _ in
                MainActor.assumeIsolated {
                    let palette = context.environment.nibtreePalette
                    let scale = max(1, context.environment.displayScale)
                    let focused = context.environment.isFocused ? focus : nil
                    context.withCGContext { cg in
                        look.draw(open: opened, lit: [hot, focused], palette: palette, scale: scale, in: cg)
                    }
                }
            }
            mark
        }
        .onContinuousHover { phase in
            switch phase {
            case .active(let spot):
                point(at: look.index(at: spot))
            case .ended:
                point(at: nil)
            }
        }
        .onTapGesture(coordinateSpace: .local) { spot in
            if let index = look.index(at: spot) {
                toggle(index)
            }
        }
        // Like a button's: the Tab key gives it the focus, a click does not.
        .focusable(!menus.isEmpty, interactions: .activate)
        .focusEffectDisabled()
        .onKeyPress(keys: [.leftArrow, .rightArrow, .home, .end, .downArrow, .return, .space]) { event in
            press(event.key)
        }
        .accessibilityRepresentation {
            HStack {
                ForEach(menus.indices, id: \.self) { index in
                    Button(menus[index].label) { toggle(index) }
                        .accessibilityValue(index == opened ? "expanded" : "collapsed")
                }
            }
            .accessibilityElement(children: .contain)
            .accessibilityLabel(label)
        }
    }

    /// The open menu, unless the menus changed and it is gone.
    private var shown: Open? {
        open.flatMap { menus.indices.contains($0.index) ? $0 : nil }
    }

    /// Over the open menu's name, which the menu opens under.
    @ViewBuilder
    private var mark: some View {
        if let shown {
            let (menu, frame) = (menus[shown.index], look.frames[shown.index])
            NMenuMark(watch: shown.watch) { name in
                let spot = NMenuPlace.point(below: name, alignEnd: false)
                return NMenu(
                    items: menu.items, x: spot.x, y: spot.y, keyboard: shown.keyboard, label: menu.label,
                    onclose: { _, _ in open = nil }, onstep: { step(by: $0) })
            }
            .id(shown.index)
            .frame(width: frame.width, height: frame.height)
        }
    }

    private func show(_ index: Int, keyboard: Bool) {
        guard menus.indices.contains(index), open?.index != index else {
            return
        }
        open = Open(index: index, keyboard: keyboard, watch: NMenuWatch())
        current = index
    }

    private func toggle(_ index: Int) {
        if open?.index == index {
            open = nil
        } else {
            // Without the mouse (VoiceOver), the menu starts on its first item.
            show(index, keyboard: !NMenuWatch.isMouseClick)
        }
    }

    /// The pointer came to a name, or left them: another menu opens only while one is open.
    private func point(at index: Int?) {
        guard index != hovered else {
            return
        }
        hovered = index
        if let index, shown != nil {
            show(index, keyboard: false)
        }
    }

    /// Left (-1) or Right (1) in the open menu: the next menu of the bar.
    private func step(by step: Int) {
        guard let shown else {
            return
        }
        show(NRoving.next(shown.index, count: menus.count, key: step < 0 ? .previous : .next), keyboard: true)
    }

    /// A key on the focused name; an open menu takes the keys before the bar.
    private func press(_ key: KeyEquivalent) -> KeyPress.Result {
        let index = min(current, menus.count - 1)
        if let move = NMenuBarLook.move(for: key) {
            current = max(0, NRoving.next(index, count: menus.count, key: move))
        } else {
            show(index, keyboard: true)
        }
        return .handled
    }
}
