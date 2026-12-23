/// A key an open menu uses.
enum NMenuKey: Equatable, Sendable {
    case up, down, home, end, left, right, enter, space, escape
    case letter(Character)
}

/// What a key or a click asks the menu's owner to do; moving inside the menu asks nothing.
enum NMenuEffect: Sendable {
    case stay
    case close
    /// Left (-1) or Right (1) in a menu of a bar: the next menu.
    case step(Int)
    /// The whole menu closes, then the command runs.
    case run(NMenuCommand)
}

/// The open menu and its open submenus: the row lit in each, and how the keys and the pointer change them. The Swift
/// side of Menu.svelte's state, where each submenu is a menu of its own, and of menuModel.ts's steps.
struct NMenuPath: Equatable, Sendable {
    /// Opened with the keyboard: a menu starts with its first item lit, a submenu too.
    let keyboard: Bool
    /// The lit row of each open menu, the outer one first.
    private(set) var lit: [Int?]
    /// The row of each open menu whose submenu is open, so one fewer than there are menus.
    private(set) var open: [Int] = []

    init(items: [NMenuItem], keyboard: Bool) {
        self.keyboard = keyboard
        lit = [keyboard ? Self.step(items, from: nil, by: 1) : nil]
    }

    /// The items of every open menu, the outer one first. A submenu whose row is gone from the items ends the list.
    func menus(from items: [NMenuItem]) -> [[NMenuItem]] {
        var menus = [items]
        var last = items
        for row in open {
            guard last.indices.contains(row), let next = last[row].submenu else {
                break
            }
            menus.append(next)
            last = next
        }
        return menus
    }

    /// The pointer came to a row: it is lit, and its submenu opens or another row's closes. A disabled row or a
    /// separator changes nothing.
    mutating func point(at row: Int, depth: Int, in items: [NMenuItem]) {
        guard let item = item(row, depth: depth, in: items), item.canHighlight else {
            return
        }
        lit[depth] = row
        if let submenu = item.submenu {
            openMenu(submenu, of: row, depth: depth)
        } else {
            close(below: depth)
        }
    }

    /// Runs the row's command, or opens its submenu.
    mutating func run(_ row: Int, depth: Int, in items: [NMenuItem]) -> NMenuEffect {
        guard let item = item(row, depth: depth, in: items), item.canHighlight else {
            return .stay
        }
        switch item {
        case .command(let command):
            return .run(command)
        case .submenu(let submenu):
            openMenu(submenu.submenu, of: row, depth: depth)
            return .stay
        case .separator:
            return .stay
        }
    }

    /// A key, for the innermost open menu. `steps`: the menu is one of a bar's, so Left and Right leave it.
    mutating func press(_ key: NMenuKey, in items: [NMenuItem], steps: Bool) -> NMenuEffect {
        let menus = menus(from: items)
        let depth = menus.count - 1
        close(below: depth)
        let list = menus[depth]
        let current = lit[depth]
        switch key {
        case .down: lit[depth] = Self.step(list, from: current, by: 1)
        case .up: lit[depth] = Self.step(list, from: current, by: -1)
        case .home: lit[depth] = Self.step(list, from: nil, by: 1)
        case .end: lit[depth] = Self.step(list, from: nil, by: -1)
        case .letter(let letter): lit[depth] = Self.match(list, from: current, letter: letter) ?? current
        case .enter, .space:
            guard let current else {
                return .stay
            }
            return run(current, depth: depth, in: items)
        case .right:
            if let current, list.indices.contains(current), let submenu = list[current].submenu {
                openMenu(submenu, of: current, depth: depth)
            } else if depth == 0, steps {
                return .step(1)
            }
        case .left:
            if depth == 0 {
                return steps ? .step(-1) : .close
            }
            close(below: depth - 1)
        case .escape:
            if depth == 0 {
                return .close
            }
            close(below: depth - 1)
        }
        return .stay
    }

    private func item(_ row: Int, depth: Int, in items: [NMenuItem]) -> NMenuItem? {
        let menus = menus(from: items)
        guard menus.indices.contains(depth), menus[depth].indices.contains(row) else {
            return nil
        }
        return menus[depth][row]
    }

    /// Opens the submenu of `row` in the menu at `depth`; one already open stays as it is.
    private mutating func openMenu(_ submenu: [NMenuItem], of row: Int, depth: Int) {
        if open.indices.contains(depth), open[depth] == row {
            return
        }
        close(below: depth)
        open.append(row)
        lit.append(keyboard ? Self.step(submenu, from: nil, by: 1) : nil)
    }

    /// Closes every submenu below the menu at `depth`.
    private mutating func close(below depth: Int) {
        open = Array(open.prefix(depth))
        lit = Array(lit.prefix(depth + 1))
    }

    /// The next item Up (-1) or Down (1) lights, past separators and disabled ones and around the ends; from nothing,
    /// the first one from that end. Nil when none can be lit.
    static func step(_ items: [NMenuItem], from row: Int?, by step: Int) -> Int? {
        let count = items.count
        let start = row ?? (step > 0 ? -1 : count)
        for tries in 0..<count {
            let next = ((start + step * (tries + 1)) % count + count) % count
            if items[next].canHighlight {
                return next
            }
        }
        return nil
    }

    /// The next item after `row` whose label starts with a typed letter, around the end.
    static func match(_ items: [NMenuItem], from row: Int?, letter: Character) -> Int? {
        let wanted = letter.lowercased()
        let start = row ?? -1
        for tries in 0..<items.count {
            let next = (start + tries + 1) % items.count
            let label = (items[next].label ?? "").drop { $0.isWhitespace }
            if items[next].canHighlight, label.lowercased().hasPrefix(wanted) {
                return next
            }
        }
        return nil
    }
}
