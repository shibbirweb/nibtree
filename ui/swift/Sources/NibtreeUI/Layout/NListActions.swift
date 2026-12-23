import AppKit
import SwiftUI

/// What a list does for a click, a key or a right click, apart from the view that hears them: the Swift side of
/// List.svelte's script. It holds the list's items and callbacks, and only a weak hold on the list's `core`, which
/// keeps these for the rows inside.
@MainActor
struct NListActions<Item> {
    let items: [Item]
    let keys: [String]
    var tree = false
    var multiple = false
    /// The field above the list keeps the focus and works it.
    var drives = false
    var fieldKeys = NListFieldKeys.enter
    var clickActivates = false
    var selected = Binding<String?>.constant(nil)
    var selection = Binding<[String]>.constant([])
    var skip: ((Item) -> Bool)?
    var level: ((Item) -> Int)?
    var expanded: ((Item) -> Bool?)?
    var onSelect: ((Item) -> Void)?
    var onActivate: ((Item) -> Void)?
    var onToggle: ((Item, Bool) -> Void)?
    var onContextMenu: ((Item, CGPoint, Bool) -> Void)?
    var onKeyDown: ((KeyPress, Bool) -> KeyPress.Result)?
    weak var core: NListCore?

    func skips(_ index: Int) -> Bool { skip?(items[index]) ?? false }

    /// The ids of the rows that can be picked, in order.
    var order: [String] {
        skip == nil ? keys : keys.indices.filter { !skips($0) }.map { keys[$0] }
    }

    /// The current row's id. A driven list always has one, like a combobox.
    var currentKey: String? {
        drives ? NListKeys.driven(selected.wrappedValue, pickable: order) : selected.wrappedValue
    }

    private var current: Int? { currentKey.flatMap { keys.firstIndex(of: $0) } }

    func isSelected(_ key: String) -> Bool {
        multiple ? selection.wrappedValue.contains(key) : currentKey == key
    }

    func select(_ index: Int?, toggle: Bool = false, range: Bool = false) {
        guard let index, items.indices.contains(index), !skips(index) else {
            return
        }
        let key = keys[index]
        if multiple {
            let now = NRowPick(ids: selection.wrappedValue, anchor: core?.anchor ?? selected.wrappedValue)
            let next = now.picking(key, order: order, toggle: toggle, range: range)
            selection.wrappedValue = next.ids
            core?.anchor = next.anchor
        }
        selected.wrappedValue = key
        onSelect?(items[index])
    }

    /// A click on the rows; `clicks` is 2 for the second of a double click.
    func press(at y: CGFloat, clicks: Int, modifiers: NSEvent.ModifierFlags) {
        guard let index = core?.spans.index(at: y), items.indices.contains(index), !skips(index) else {
            return
        }
        if !drives {
            core?.takeFocus?()
        }
        select(
            index, toggle: modifiers.contains(.command) || modifiers.contains(.control),
            range: modifiers.contains(.shift))
        if clickActivates || clicks == 2 {
            onActivate?(items[index])
        }
    }

    /// A right click on the rows selects the row first, then asks for its menu.
    func rightClick(at y: CGFloat, inWindow spot: CGPoint) {
        guard let index = core?.spans.index(at: y), items.indices.contains(index), !skips(index) else {
            return
        }
        if !isSelected(keys[index]) {
            select(index)
        }
        onContextMenu?(items[index], spot, false)
    }

    /// A key in the list, or (`fromField`) in the field above it; the app's `onKeyDown` sees it first.
    func key(_ press: KeyPress, fromField: Bool) -> KeyPress.Result {
        if onKeyDown?(press, fromField) == .handled {
            return .handled
        }
        guard let input = NListInput(press) else {
            return .ignored
        }
        return handle(input, fromField: fromField) ? .handled : .ignored
    }

    /// Carries out a key's command; returns whether the key was used.
    func handle(_ input: NListInput, fromField: Bool) -> Bool {
        let state = NListState(
            current: current, count: items.count, tree: tree, multiple: multiple, skip: { skips($0) },
            level: { level?(items[$0]) ?? 0 }, expanded: { expanded?(items[$0]) })
        let command =
            fromField ? NListKeys.fieldCommand(input, fieldKeys, state) : NListKeys.command(input, state)
        guard let command else {
            return false
        }
        switch command {
        case .move(let index, let range):
            move(to: index, range: range)
        case .toggle(let index, let open):
            onToggle?(items[index], open)
        case .activate(let index):
            onActivate?(items[index])
        case .menu(let index):
            onContextMenu?(items[index], core?.menuSpot(under: index) ?? .zero, true)
        case .selectAll:
            selectAll()
        case .enter(let index):
            core?.takeFocus?()
            if index != nil {
                move(to: index, range: false)
            }
        }
        return true
    }

    func selectAll() {
        selection.wrappedValue = order
    }

    private func move(to index: Int?, range: Bool) {
        select(index, range: range)
        core?.reveal { index }
    }
}

extension NListInput {
    /// A key press as the list's rules know it; nil for a key no list uses.
    init?(_ press: KeyPress) {
        guard let key = Key(press.key) else {
            return nil
        }
        self.init(
            key: key, shift: press.modifiers.contains(.shift), command: press.modifiers.contains(.command),
            control: press.modifiers.contains(.control), option: press.modifiers.contains(.option))
    }
}

extension NListInput.Key {
    init?(_ key: KeyEquivalent) {
        switch key {
        case .upArrow: self = .step(.up)
        case .downArrow: self = .step(.down)
        case .home: self = .step(.home)
        case .end: self = .step(.end)
        case .pageUp: self = .step(.pageUp)
        case .pageDown: self = .step(.pageDown)
        case .leftArrow: self = .left
        case .rightArrow: self = .right
        // Return, and Enter on the number pad.
        case .return, KeyEquivalent("\u{3}"): self = .enter
        // AppKit's characters for F10 and the menu key.
        case KeyEquivalent("\u{F70D}"): self = .f10
        case KeyEquivalent("\u{F735}"): self = .menu
        default:
            guard key.character.isLetter else {
                return nil
            }
            self = .letter(key.character)
        }
    }
}

extension NListCore {
    /// Where a row's menu opens from the keyboard, in the window: under the row's start, like a right click there.
    @MainActor
    func menuSpot(under index: Int) -> CGPoint? {
        host?.inWindow(CGPoint(x: NListCore.menuInset, y: spans.top(index + 1)))
    }

    /// The web's `rect.left + 24`.
    private static let menuInset: CGFloat = 24
}
