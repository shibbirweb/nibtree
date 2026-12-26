/// Settings > Editor > Tab limit (`src/lib/stores/tabLimit.ts`): past it, opening a file closes the file tab that was
/// used least recently. Unsaved and pinned tabs never close by it, so the strip may grow past it, and only files count.
enum TabLimit {
    static let none = 0
    /// Single tab mode: a new file takes the place of the one on the screen.
    static let single = 1

    /// The file tabs to close, the ones used longest ago first. `lastUsed` grows with each use; a tab without one is
    /// the oldest. `kept` is the tab that was just opened.
    static func evictions(
        from tabs: [EditorTab], lastUsed: [PathKey: Int], limit: Int, kept: String?
    ) -> [String] {
        let keptKey = kept.map { PathKey($0) }
        return evicted(tabs, lastUsed: lastUsed, limit: limit) { tabs[$0].key == keptKey }.map { tabs[$0].path }
    }

    /// The same by the places of the tabs, as one file may be there twice, in two groups.
    static func evicted(
        _ tabs: [EditorTab], lastUsed: [PathKey: Int], limit: Int, isKept: (Int) -> Bool
    ) -> [Int] {
        guard limit > none else {
            return []
        }
        let files = tabs.indices.filter { TabKind.isFile(tabs[$0].path) }
        let excess = files.count - limit
        guard excess > 0 else {
            return []
        }
        let age = { (index: Int) in lastUsed[tabs[index].key] ?? -1 }
        let closable = files.filter { !tabs[$0].isDirty && !tabs[$0].isPinned && !isKept($0) }
        return Array(closable.sorted { (age($0), $0) < (age($1), $1) }.prefix(excess))
    }
}
