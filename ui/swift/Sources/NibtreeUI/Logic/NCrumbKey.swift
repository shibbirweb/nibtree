/// A key a crumb's list knows, and what it does there (ui/web logic/crumbs.ts `crumbPopupKey`).
enum NCrumbKey: Sendable {
    case up, down, pageUp, pageDown, home, end, enter, escape, tab

    enum Action: Equatable, Sendable {
        case select(Int)
        case pick, close
        /// Tab stays in the list.
        case keep
    }

    /// How far the key moves the highlight; nil for a key that does not move it by rows.
    var step: Int? {
        switch self {
        case .up: -1
        case .down: 1
        case .pageUp: -NPaletteMove.page
        case .pageDown: NPaletteMove.page
        case .home, .end, .enter, .escape, .tab: nil
        }
    }

    /// Nil when the key is not the list's: Home and End move the caret once something is typed.
    func action(selected: Int, count: Int, query: String) -> Action? {
        if let step {
            return .select(NPaletteMove.next(from: selected, count: count, by: step))
        }
        switch self {
        case .home: return query.isEmpty ? .select(0) : nil
        case .end: return query.isEmpty ? .select(max(0, count - 1)) : nil
        case .enter: return selected >= 0 && selected < count ? .pick : nil
        case .escape: return .close
        default: return .keep
        }
    }
}
