import Foundation

/// How keys in a filter field work the list under it: `enter`, Down or Enter moves the focus into the list; `drive`,
/// the field keeps the focus while Up, Down, the page keys and Enter work the list.
public enum NListFieldKeys: String, CaseIterable, Sendable {
    case enter, drive
}

/// A key that moves a list's current row.
enum NListStep: Sendable {
    case up, down, home, end, pageUp, pageDown
}

/// A key press a list looks at.
struct NListInput: Equatable, Sendable {
    enum Key: Equatable, Sendable {
        case step(NListStep)
        case left, right, enter, menu, f10
        case letter(Character)
    }

    let key: Key
    var shift = false
    var command = false
    var control = false
    var option = false

    var modified: Bool { shift || command || control || option }
}

/// What a list tells its key rules: its current row, and what is known of its rows.
struct NListState {
    var current: Int?
    var count: Int
    var tree = false
    var multiple = false
    var skip: (Int) -> Bool = { _ in false }
    var level: (Int) -> Int = { _ in 0 }
    /// Whether a tree row is open; nil for a row that cannot fold.
    var expanded: (Int) -> Bool? = { _ in nil }
}

/// What a key asks a list to do. A move to nil (no row can be picked) does nothing, but the key is used.
enum NListCommand: Equatable, Sendable {
    case move(Int?, range: Bool)
    case toggle(Int, open: Bool)
    case activate(Int)
    case menu(Int)
    case selectAll
    /// The focus goes into the list, and to a row when none was current.
    case enter(Int?)
}

/// Keys in a list and in the field above it: the Swift side of ui/web `logic/listKeys.ts`, `listNav.ts` and
/// `listField.ts`.
enum NListKeys {
    /// Rows Page Up and Page Down move by.
    static let pageRows = 10

    /// The row a key moves to from `current`; rows that cannot be picked are passed over, and the ends stop it.
    static func next(from current: Int?, _ step: NListStep, count: Int, skip: (Int) -> Bool) -> Int? {
        guard let first = (0..<max(0, count)).first(where: { !skip($0) }) else {
            return nil
        }
        func last() -> Int {
            (0..<count).last { !skip($0) } ?? first
        }
        if step == .end {
            return last()
        }
        guard step != .home, let current else {
            return first
        }
        switch step {
        case .up, .pageUp:
            let target = current - (step == .up ? 1 : pageRows)
            return target < 0 ? first : (0...min(target, count - 1)).last { !skip($0) } ?? first
        case .down, .pageDown, .home, .end:
            let target = max(0, current + (step == .down ? 1 : pageRows))
            return target >= count ? last() : (target..<count).first { !skip($0) } ?? last()
        }
    }

    /// The nearest row above `index` with a smaller level: its parent in a tree.
    static func parent(of index: Int, level: (Int) -> Int) -> Int? {
        let own = level(index)
        return (0..<max(0, index)).last { level($0) < own }
    }

    /// A key pressed in the list itself.
    static func command(_ input: NListInput, _ state: NListState) -> NListCommand? {
        switch input.key {
        case .step(let step):
            let index = next(from: state.current, step, count: state.count, skip: state.skip)
            return .move(index, range: state.multiple && input.shift)
        case .left:
            return state.tree ? state.current.flatMap { fold($0, state) } : nil
        case .right:
            return state.tree ? state.current.flatMap { unfold($0, state) } : nil
        case .enter:
            return state.current.map { .activate($0) }
        case .menu:
            return state.current.map { .menu($0) }
        case .f10:
            return input.shift ? state.current.map { .menu($0) } : nil
        case .letter(let letter):
            return state.multiple && letter == "a" && (input.command || input.control) ? .selectAll : nil
        }
    }

    /// Left: folds an open row, else moves to its parent.
    private static func fold(_ index: Int, _ state: NListState) -> NListCommand? {
        if state.expanded(index) == true {
            return .toggle(index, open: false)
        }
        return parent(of: index, level: state.level).map { .move($0, range: false) }
    }

    /// Right: opens a closed row, or moves to an open one's first child.
    private static func unfold(_ index: Int, _ state: NListState) -> NListCommand? {
        guard let open = state.expanded(index) else {
            return nil
        }
        if !open {
            return .toggle(index, open: true)
        }
        let child = index + 1
        return child < state.count && state.level(child) > state.level(index) ? .move(child, range: false) : nil
    }

    /// A key pressed in the field above the list; nil leaves it to the field.
    static func fieldCommand(_ input: NListInput, _ mode: NListFieldKeys, _ state: NListState) -> NListCommand? {
        let move = { (step: NListStep) -> NListCommand in
            .move(next(from: state.current, step, count: state.count, skip: state.skip), range: false)
        }
        if mode == .drive {
            // Ctrl+N and Ctrl+P move like the arrows; Enter with Shift or Cmd still picks (the caller reads the keys).
            let controlOnly = input.control && !input.command && !input.option && !input.shift
            if controlOnly, input.key == .letter("n") || input.key == .letter("p") {
                return move(input.key == .letter("n") ? .down : .up)
            }
            if input.key == .enter, !input.option {
                return state.current.map { .activate($0) }
            }
        }
        if input.modified {
            return nil
        }
        switch (mode, input.key) {
        case (.enter, .step(.down)), (.enter, .enter):
            let first = next(from: nil, .home, count: state.count, skip: state.skip)
            return .enter(state.current == nil ? first : nil)
        case (.drive, .step(let step)) where step != .home && step != .end:
            return move(step)
        default:
            return nil
        }
    }

    /// The row a driven list highlights: the current one while it is still listed, else the first that can be picked.
    static func driven(_ current: String?, pickable: [String]) -> String? {
        if let current, pickable.contains(current) {
            return current
        }
        return pickable.first
    }
}

/// Selecting rows like a file list: a click selects one, Cmd or Ctrl adds or removes one, Shift selects the range from
/// the anchor (the last row clicked without Shift). The Swift side of ui/web `logic/treeSelect.ts`.
struct NRowPick: Equatable, Sendable {
    var ids: [String]
    var anchor: String?

    func picking(_ id: String, order: [String], toggle: Bool, range: Bool) -> NRowPick {
        if range, let anchor, let from = order.firstIndex(of: anchor), let to = order.firstIndex(of: id) {
            return NRowPick(ids: Array(order[min(from, to)...max(from, to)]), anchor: anchor)
        }
        if toggle {
            return NRowPick(ids: ids.contains(id) ? ids.filter { $0 != id } : ids + [id], anchor: id)
        }
        return NRowPick(ids: [id], anchor: id)
    }
}
