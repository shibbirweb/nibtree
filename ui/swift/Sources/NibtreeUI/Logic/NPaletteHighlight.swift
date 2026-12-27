import AppKit

/// The highlighted row of a command palette (ui/web logic/paletteHighlight.svelte.ts): the preferred (or first
/// pickable) row after a new query, the same item while the items refresh for the same query (results streaming in),
/// the same place when the highlighted item went (removed from the list), moved by keys and the pointer.
struct NPaletteHighlight: Equatable, Sendable {
    /// The highlighted item's place; -1 for none.
    private(set) var index = 0
    private var lastQuery: String?
    private var lastId: String?

    private static func pickable(_ items: [NPaletteItem]) -> [Int] {
        items.indices.filter { !items[$0].disabled }
    }

    /// The highlight for these items and this query. Asked again with the same ones, it stays as it is.
    func updated(items: [NPaletteItem], query: String, preferred: String?) -> NPaletteHighlight {
        let same = query == lastQuery
        var next = self
        if same, let lastId, let kept = items.firstIndex(where: { $0.id == lastId }), !items[kept].disabled {
            next.index = kept
        } else if same, lastId != nil, !items.isEmpty {
            // The highlighted item went (removed): stay at the same place.
            next.index = min(index, items.count - 1)
        } else {
            let wanted = same ? nil : items.firstIndex { $0.id == preferred && !$0.disabled }
            next.index = wanted ?? items.firstIndex { !$0.disabled } ?? -1
        }
        next.lastQuery = query
        next.remember(items)
        return next
    }

    /// Moved by `step` pickable rows: single steps wrap around, page steps stop at the ends.
    func stepped(by step: Int, items: [NPaletteItem]) -> NPaletteHighlight {
        let pickable = Self.pickable(items)
        let place = NPaletteMove.next(from: pickable.firstIndex(of: index) ?? -1, count: pickable.count, by: step)
        return moved(to: pickable.indices.contains(place) ? pickable[place] : -1, items: items)
    }

    func moved(to index: Int, items: [NPaletteItem]) -> NPaletteHighlight {
        var next = self
        next.index = index
        next.remember(items)
        return next
    }

    private mutating func remember(_ items: [NPaletteItem]) {
        lastId = items.indices.contains(index) ? items[index].id : nil
    }
}

/// What a key in a command palette's field does.
enum NPaletteAction: Equatable, Sendable {
    case step(Int)
    case pick, close
}

extension NCrumbKey {
    /// Nil when the key is not the palette's. With `ownList` (the caller's results) only Escape is.
    func paletteAction(ownList: Bool, highlighted index: Int) -> NPaletteAction? {
        if self == .escape {
            return .close
        }
        guard !ownList else {
            return nil
        }
        if let step {
            return .step(step)
        }
        return self == .enter && index >= 0 ? .pick : nil
    }

    /// The key for a list that the field drives; nil for one that no list uses.
    func listInput(_ held: NSEvent.ModifierFlags) -> NListInput? {
        let step: NListStep
        switch self {
        case .up: step = .up
        case .down: step = .down
        case .pageUp: step = .pageUp
        case .pageDown: step = .pageDown
        case .enter:
            return NListInput(
                key: .enter, shift: held.contains(.shift), command: held.contains(.command),
                control: held.contains(.control), option: held.contains(.option))
        case .home, .end, .escape, .tab: return nil
        }
        // Ctrl+N and Ctrl+P are the arrows here already.
        return NListInput(key: .step(step))
    }
}
