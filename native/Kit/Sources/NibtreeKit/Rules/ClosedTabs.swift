/// Reopen Closed Tab: the tabs that closed last, kept while the window is open (`src/lib/stores/closedTabs.ts`).
struct ClosedTab: Equatable, Sendable {
    /// Of a file, or of a tab that can be made again from its path.
    let path: String
    /// Where it was in its strip.
    let index: Int
    var isPreview = false
    var isPinned = false
    var position: TabPosition?
    /// The place of its group among the groups.
    var side = 0
}

struct ClosedTabs: Equatable, Sendable {
    static let most = 20

    /// The newest last. No path is in it twice.
    private(set) var tabs: [ClosedTab] = []

    mutating func push(_ closed: [ClosedTab]) {
        let closing = Set(closed.map { PathKey($0.path) })
        tabs = Array((tabs.filter { !closing.contains(PathKey($0.path)) } + closed).suffix(Self.most))
    }

    /// Takes out the newest tab that can open again. The ones on the way that cannot are dropped: they never can.
    mutating func pop(where canReopen: (ClosedTab) -> Bool) -> ClosedTab? {
        while let tab = tabs.popLast() {
            if canReopen(tab) {
                return tab
            }
        }
        return nil
    }

    /// The editor of a closed tab says where its caret was while it goes away.
    mutating func setPosition(_ position: TabPosition, of tabPath: String) {
        if let index = tabs.lastIndex(where: { PathKey($0.path) == PathKey(tabPath) }) {
            tabs[index].position = position
        }
    }
}

extension TabStripState {
    /// Puts a closed tab back at its old place, or at the end, and shows it. It comes back as one that stays.
    mutating func reopen(_ closed: ClosedTab) {
        if !has(closed.path) {
            tabs.insert(
                EditorTab(path: closed.path, isPinned: closed.isPinned), at: min(max(0, closed.index), tabs.count))
        }
        active = closed.path
    }
}
